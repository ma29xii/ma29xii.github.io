import Foundation

/// Satz aus Hevy in unserer Form (kg, Reserve in Wiederholungen).
struct HevySetDraft: Sendable, Equatable {
    var exerciseName: String
    var weight: Double
    var reps: Int
    var rir: Int          // −1 = nicht erfasst
    var isWarmup: Bool
}

struct HevySessionDraft: Sendable, Equatable {
    var hevyID: String
    var title: String
    var start: Date
    var end: Date
    var sets: [HevySetDraft]
    /// Übungsname → Muskelgruppe (aus den Hevy-Vorlagen).
    var muscles: [String: String]

    /// Stabile Kennung für `WorkoutSession.draftID`: Hevy-IDs sind UUIDs, sonst ein fester Hash.
    var draftID: UUID { HevyMapper.uuid(for: hevyID) }
}

struct HevyRoutineItemDraft: Sendable, Equatable {
    var exerciseName: String
    var muscle: String
    var sets: Int
    var reps: Int
    var weight: Double
    var restSeconds: Int
    var superset: Int?
}

struct HevyRoutineDraft: Sendable, Equatable {
    var name: String
    var folder: String?
    var items: [HevyRoutineItemDraft]
}

enum HevyMapper {
    static func uuid(for id: String) -> UUID {
        if let u = UUID(uuidString: id) { return u }
        // FNV-1a über zwei Läufe, deterministisch (kein Kryptoschutz nötig).
        func fnv(_ seed: UInt64) -> UInt64 {
            var h: UInt64 = 0xcbf29ce484222325 ^ seed
            for b in id.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
            return h
        }
        let a = fnv(0), b = fnv(0x9e3779b97f4a7c15)
        let bytes = withUnsafeBytes(of: a.bigEndian) { Array($0) } + withUnsafeBytes(of: b.bigEndian) { Array($0) }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    /// Hevy-Muskelgruppe → Gruppe unserer Bibliothek.
    static func group(forMuscle hevy: String?) -> String {
        switch hevy?.lowercased() {
        case "chest": "Brust"
        case "shoulders": "Schultern"
        case "biceps", "triceps", "forearms": "Arme"
        case "abdominals": "Rumpf"
        case "lats", "upper_back", "traps", "lower_back": "Rücken"
        case "quadriceps", "hamstrings", "glutes", "calves", "abductors", "adductors": "Beine"
        default: "Sonstiges"
        }
    }

    /// RIR aus RPE (RPE 10 = 0 übrig). Ohne Angabe −1.
    static func rir(fromRPE rpe: Double?) -> Int {
        guard let rpe, rpe.isFinite, rpe > 0 else { return -1 }
        return max(0, min(4, Int((10 - rpe).rounded())))
    }

    static func muscleMap(_ templates: [HevyExerciseTemplate]) -> [String: String] {
        Dictionary(templates.map { ($0.id, group(forMuscle: $0.primaryMuscleGroup)) }, uniquingKeysWith: { a, _ in a })
    }

    /// Cardio-Sätze ohne Gewicht und ohne Wiederholungen entfallen; unsere Satzliste kennt nur Kraft.
    /// Ohne Kraftsatz ergibt sich nil.
    static func session(from w: HevyWorkout, templateGroups: [String: String]) -> HevySessionDraft? {
        var sets: [HevySetDraft] = []
        var muscles: [String: String] = [:]
        for ex in w.exercises.sorted(by: { ($0.index ?? 0) < ($1.index ?? 0) }) {
            let name = ex.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            if let id = ex.exerciseTemplateId, let g = templateGroups[id] { muscles[name] = g }
            for s in ex.sets.sorted(by: { ($0.index ?? 0) < ($1.index ?? 0) }) {
                guard s.reps != nil || s.weightKg != nil else { continue }
                let weight = max(0, s.weightKg ?? 0)
                guard weight.isFinite else { continue }
                sets.append(HevySetDraft(exerciseName: name, weight: weight, reps: max(0, s.reps ?? 0),
                                         rir: rir(fromRPE: s.rpe), isWarmup: s.type == "warmup"))
            }
        }
        guard !sets.isEmpty else { return nil }
        let end = w.endTime >= w.startTime ? w.endTime : w.startTime
        let title = w.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return HevySessionDraft(hevyID: w.id, title: title.isEmpty ? "Hevy-Training" : title, start: w.startTime, end: end,
                                sets: sets, muscles: muscles)
    }

    static func routine(from r: HevyRoutine, folders: [Int: String], templateGroups: [String: String]) -> HevyRoutineDraft? {
        let name = r.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let items: [HevyRoutineItemDraft] = r.exercises.sorted(by: { ($0.index ?? 0) < ($1.index ?? 0) }).compactMap { ex in
            let title = ex.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, !ex.sets.isEmpty else { return nil }
            let first = ex.sets.first { $0.type != "warmup" } ?? ex.sets[0]
            let reps = first.reps ?? first.repRange?.start ?? 8
            return HevyRoutineItemDraft(
                exerciseName: title,
                muscle: ex.exerciseTemplateId.flatMap { templateGroups[$0] } ?? "Sonstiges",
                sets: ex.sets.filter { $0.type != "warmup" }.count.nonZero ?? ex.sets.count,
                reps: max(1, reps), weight: max(0, first.weightKg ?? 0),
                restSeconds: min(300, max(30, ex.restSeconds ?? 90)), superset: ex.supersetsId)
        }
        guard !items.isEmpty else { return nil }
        return HevyRoutineDraft(name: name, folder: r.folderId.flatMap { folders[$0] }, items: items)
    }

    /// Doppelt, wenn die Hevy-Kennung schon vorkommt oder ein vorhandenes Training fast zeitgleich beginnt
    /// (z. B. aus Apple Health oder früherem Eigenimport).
    static func isDuplicate(_ d: HevySessionDraft, existing: [(draftID: UUID?, start: Date)], tolerance: TimeInterval = 120) -> Bool {
        existing.contains { $0.draftID == d.draftID || abs($0.start.timeIntervalSince(d.start)) <= tolerance }
    }
}

private extension Int {
    var nonZero: Int? { self == 0 ? nil : self }
}
