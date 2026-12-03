import Foundation

/// Zusatzwerte für die neuen Widget-Varianten, die die bisherigen Widget-Dateien nicht tragen.
/// Alle Felder sind optional: was die App nicht liefert, zeigt das Widget ehrlich als „–“ oder leer.
struct WidgetDayExtras: Codable, Equatable, Sendable {
    struct Muscle: Codable, Equatable, Sendable {
        let name: String
        /// 1 = voll erholt.
        let fraction: Double
    }

    /// Beginn des Kalendertags, für den die Werte gelten.
    var day: Date
    var coach: String?
    var kcalEaten: Int?
    var kcalGoal: Int?
    var mood: Int?
    var training: String?
    var trainingDetail: String?
    var muscles: [Muscle]?
}

struct WidgetDayExtrasStore: Sendable {
    let fileURL: URL?

    static var shared: Self {
        let directory = WidgetSnapshotStore.shared.fileURL?.deletingLastPathComponent()
        return Self(fileURL: directory?.appendingPathComponent("forma-day-extras-v1.json"))
    }

    func read() -> WidgetDayExtras? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(WidgetDayExtras.self, from: data)
    }

    /// `true`, wenn sich der Inhalt geändert hat. `nil` löscht die Datei.
    func replace(with extras: WidgetDayExtras?) throws -> Bool {
        guard let fileURL else { throw CocoaError(.fileNoSuchFile) }
        let options: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        guard let extras else {
            do {
                try FileManager.default.removeItem(at: fileURL)
            } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
                return false
            }
            return true
        }
        guard read() != extras else { return false }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(extras).write(to: fileURL, options: options)
        return true
    }
}

extension WidgetDay {
    /// Mindestens ein Wert ist da; sonst zeigt das Widget den Hinweis statt leerer Ringe.
    var hasValues: Bool {
        recovery != nil || sleep != nil || strain != nil || bedtimeMinute != nil || kcalEaten != nil
            || waterMl != nil || coach != nil
    }

    /// Baut das Anzeigebild aus den Widget-Dateien. Werte eines anderen Kalendertags zählen nicht.
    static func assemble(today: WidgetSnapshot?, day: DayWidgetSnapshot?, waterMl: Double?, waterGoalMl: Double?,
                         extras: WidgetDayExtras?, now: Date, calendar: Calendar = .autoupdatingCurrent) -> WidgetDay {
        var result = WidgetDay()
        let scores = today.flatMap { $0.isCurrent(at: now, calendar: calendar) ? $0 : nil }
        let values = day.flatMap { $0.isCurrent(at: now, calendar: calendar) ? $0 : nil }
        result.recovery = scores?.recovery
        result.sleep = scores?.sleep ?? values?.sleepScore
        result.strain = scores?.strain ?? values?.strain
        result.sleepMinutes = values?.sleepMinutes
        if let need = values?.sleepNeedMinutes { result.sleepNeedMinutes = need }
        if let bed = values?.bedtime {
            let parts = calendar.dateComponents([.hour, .minute], from: bed)
            result.bedtimeMinute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            result.minutesUntilBed = Int((bed.timeIntervalSince(now) / 60).rounded(.up))
        }
        if let waterMl, waterMl.isFinite {
            result.waterMl = Int(waterMl.rounded())
            if let waterGoalMl, waterGoalMl.isFinite, waterGoalMl > 0 { result.waterGoalMl = Int(waterGoalMl.rounded()) }
        }
        if let extras, calendar.isDate(extras.day, inSameDayAs: now) {
            result.coach = extras.coach
            result.kcalEaten = extras.kcalEaten
            if let goal = extras.kcalGoal, goal > 0 { result.kcalGoal = goal }
            result.mood = extras.mood.flatMap { (1...5).contains($0) ? $0 : nil }
            result.training = extras.training
            result.trainingDetail = extras.trainingDetail
            result.muscles = (extras.muscles ?? []).map { .init(name: $0.name, fraction: min(1, max(0, $0.fraction))) }
        }
        if let interval = calendar.dateInterval(of: .day, for: now), interval.duration > 0 {
            result.nowFraction = min(1, max(0, now.timeIntervalSince(interval.start) / interval.duration))
        }
        return result
    }
}
