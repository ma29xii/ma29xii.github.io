import Foundation
import SwiftData

struct HevyImportReport: Sendable, Equatable {
    var workoutsAdded = 0
    var workoutsUpdated = 0
    var duplicates = 0
    var skippedWithoutSets = 0
    var routinesAdded = 0
    var deleted = 0
    var summary: String {
        "\(workoutsAdded) neu, \(workoutsUpdated) aktualisiert, \(routinesAdded) Routinen"
    }
}

/// Zustand der Verbindung: Schlüssel im Schlüsselbund, Zeitpunkte in UserDefaults.
enum HevySettings {
    static let keyName = "hevy-api-key"
    static let lastImportKey = "forma.hevy.lastImport"
    static let lastSyncKey = "forma.hevy.lastSync"

    static var apiKey: String? { Keychain.get(keyName) }
    static var isConnected: Bool { !(apiKey ?? "").isEmpty }
    static var lastImport: Date? { UserDefaults.standard.object(forKey: lastImportKey) as? Date }
    static var lastSync: Date? { UserDefaults.standard.object(forKey: lastSyncKey) as? Date }

    static func connect(key: String) { Keychain.set(key.trimmingCharacters(in: .whitespacesAndNewlines), for: keyName) }

    /// Trennen löscht Schlüssel und Importstand, nicht die schon importierten Trainings.
    static func disconnect() {
        Keychain.set(nil, for: keyName)
        UserDefaults.standard.removeObject(forKey: lastImportKey)
        UserDefaults.standard.removeObject(forKey: lastSyncKey)
    }
}

@MainActor
enum HevyImporter {
    /// Schreibt Entwürfe in den Speicher. `replaceExisting`: bekannte Hevy-Trainings werden ersetzt (Ereignis „updated“).
    static func apply(_ drafts: [HevySessionDraft], in context: ModelContext, replaceExisting: Bool,
                      report: inout HevyImportReport) {
        var existing = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
        var known = Set(((try? context.fetch(FetchDescriptor<Exercise>())) ?? []).map(\.name))
        for d in drafts {
            if let same = existing.first(where: { $0.draftID == d.draftID }) {
                guard replaceExisting else { report.duplicates += 1; continue }
                context.delete(same)
                existing.removeAll { $0 === same }
                report.workoutsUpdated += 1
            } else if HevyMapper.isDuplicate(d, existing: existing.map { ($0.draftID, $0.start) }) {
                report.duplicates += 1
                continue
            } else {
                report.workoutsAdded += 1
            }
            let session = WorkoutSession(title: d.title, start: d.start, end: d.end)
            session.draftID = d.draftID
            context.insert(session)
            for (i, s) in d.sets.enumerated() {
                let rec = SetRecord(order: i, exerciseName: s.exerciseName, weight: s.weight, reps: s.reps, rir: s.rir, isWarmup: s.isWarmup)
                context.insert(rec)
                rec.session = session
            }
            for name in Set(d.sets.map(\.exerciseName)) where !known.contains(name) {
                context.insert(Exercise(name: name, muscle: d.muscles[name] ?? "Sonstiges", equipment: "Hevy", isCustom: true))
                known.insert(name)
            }
            existing.append(session)
        }
        try? context.save()
    }

    /// Routinen mit gleichem Namen bleiben unberührt.
    static func apply(_ drafts: [HevyRoutineDraft], in context: ModelContext, report: inout HevyImportReport) {
        let names = Set(((try? context.fetch(FetchDescriptor<Routine>())) ?? []).map(\.name))
        for d in drafts where !names.contains(d.name) {
            let routine = Routine(name: d.name)
            routine.folder = d.folder
            context.insert(routine)
            for (i, it) in d.items.enumerated() {
                let item = RoutineItem(order: i, exerciseName: it.exerciseName, muscle: it.muscle, sets: it.sets,
                                       reps: it.reps, weight: it.weight, restSeconds: it.restSeconds)
                context.insert(item)
                item.superset = it.superset
                item.routine = routine
            }
            report.routinesAdded += 1
        }
        try? context.save()
    }

    /// Voll- oder Folgeimport. Erster Lauf: alle Workouts; danach nur Ereignisse seit dem letzten Lauf.
    static func run(client: HevyClient, context: ModelContext, now: Date = .now) async throws -> HevyImportReport {
        var report = HevyImportReport()
        let groups = HevyMapper.muscleMap(try await client.allTemplates())
        if let since = HevySettings.lastSync {
            let events = try await client.events(since: since)
            let updated = events.compactMap(\.workout)
            let drafts = updated.compactMap { HevyMapper.session(from: $0, templateGroups: groups) }
            report.skippedWithoutSets += updated.count - drafts.count
            apply(drafts, in: context, replaceExisting: true, report: &report)
            report.deleted = events.filter { $0.type == "deleted" }.count   // lokal bleibt erhalten, nur gemeldet
        } else {
            let all = try await client.allWorkouts()
            let drafts = all.compactMap { HevyMapper.session(from: $0, templateGroups: groups) }
            report.skippedWithoutSets += all.count - drafts.count
            apply(drafts, in: context, replaceExisting: false, report: &report)
        }
        let folders = Dictionary(try await client.allFolders().map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
        let routines = try await client.allRoutines().compactMap { HevyMapper.routine(from: $0, folders: folders, templateGroups: groups) }
        apply(routines, in: context, report: &report)
        UserDefaults.standard.set(now, forKey: HevySettings.lastImportKey)
        UserDefaults.standard.set(now, forKey: HevySettings.lastSyncKey)
        return report
    }
}
