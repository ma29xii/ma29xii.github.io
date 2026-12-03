import Foundation

// Hevy-API (https://api.hevyapp.com, Header `api-key`, Hevy Pro nötig). Alle Typen sind reine Werte und Sendable.
// Feldnamen laut Hevy-Antworten (snake_case, über convertFromSnakeCase gelesen). Unbekannte Felder werden ignoriert.

struct HevySet: Codable, Sendable, Equatable {
    var index: Int?
    /// normal, warmup, dropset, failure
    var type: String?
    var weightKg: Double?
    var reps: Int?
    var distanceMeters: Double?
    var durationSeconds: Double?
    var rpe: Double?
    var customMetric: Double?
    var repRange: HevyRepRange?
}

struct HevyRepRange: Codable, Sendable, Equatable {
    var start: Int?
    var end: Int?
}

struct HevyExercise: Codable, Sendable, Equatable {
    var index: Int?
    var title: String
    var notes: String?
    var exerciseTemplateId: String?
    var supersetsId: Int?
    var restSeconds: Int?
    var sets: [HevySet]
}

struct HevyWorkout: Codable, Sendable, Equatable {
    var id: String
    var title: String
    var description: String?
    var startTime: Date
    var endTime: Date
    var updatedAt: Date?
    var createdAt: Date?
    var exercises: [HevyExercise]
}

struct HevyRoutine: Codable, Sendable, Equatable {
    var id: String
    var title: String
    var folderId: Int?
    var notes: String?
    var exercises: [HevyExercise]
}

struct HevyRoutineFolder: Codable, Sendable, Equatable {
    var id: Int
    var title: String
}

struct HevyExerciseTemplate: Codable, Sendable, Equatable {
    var id: String
    var title: String
    var type: String?
    var primaryMuscleGroup: String?
    var isCustom: Bool?
}

struct HevyWorkoutEvent: Codable, Sendable, Equatable {
    /// updated oder deleted
    var type: String
    var workout: HevyWorkout?
    var id: String?
    var deletedAt: Date?
}

// Seitenhüllen. Die Listenfeld-Namen unterscheiden sich je Endpunkt.
struct HevyWorkoutsPage: Codable, Sendable { var page: Int; var pageCount: Int; var workouts: [HevyWorkout] }
struct HevyRoutinesPage: Codable, Sendable { var page: Int; var pageCount: Int; var routines: [HevyRoutine] }
struct HevyFoldersPage: Codable, Sendable { var page: Int; var pageCount: Int; var routineFolders: [HevyRoutineFolder] }
struct HevyTemplatesPage: Codable, Sendable { var page: Int; var pageCount: Int; var exerciseTemplates: [HevyExerciseTemplate] }
struct HevyEventsPage: Codable, Sendable { var page: Int; var pageCount: Int; var events: [HevyWorkoutEvent] }
struct HevyWorkoutCount: Codable, Sendable { var workoutCount: Int }

enum HevyJSON {
    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = parse(text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Datum \(text)"))
        }
        return d
    }

    static func parse(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return withFraction.date(from: text) ?? plain.date(from: text)
    }

    static func timestamp(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }
}
