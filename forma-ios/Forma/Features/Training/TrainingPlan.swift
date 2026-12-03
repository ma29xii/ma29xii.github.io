import Foundation

/// Wochenplan fürs Training: je Wochentag eine Routine (oder frei). Wird in UserDefaults gehalten.
struct TrainingPlan: Codable, Equatable, Sendable {
    /// Schlüssel 1 (Montag) … 7 (Sonntag), Wert: Kennung der Routine (`token`). Ältere Stände enthalten noch Namen.
    var days: [Int: String] = [:]

    /// Feste Kennung einer gespeicherten Routine; bleibt beim Umbenennen gleich.
    static func token(_ routine: Routine) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(routine.persistentModelID)).flatMap { String(data: $0, encoding: .utf8) } ?? routine.name
    }

    static func isToken(_ value: String) -> Bool { value.hasPrefix("{") }

    /// Ersetzt gespeicherte Routinennamen durch Kennungen; Namen ohne passende Routine fallen weg.
    mutating func migrateLegacyNames(_ tokenByName: [String: String]) {
        for (day, value) in days where !Self.isToken(value) {
            if let token = tokenByName[value] { days[day] = token } else { days[day] = nil }
        }
    }

    static let storageKey = "forma.trainingPlan"

    /// Montag = 1 … Sonntag = 7, unabhängig von der Kalendereinstellung.
    static func weekday(of date: Date, calendar: Calendar = .current) -> Int {
        let w = calendar.component(.weekday, from: date)   // 1 = Sonntag
        return w == 1 ? 7 : w - 1
    }

    func routineToken(on date: Date, calendar: Calendar = .current) -> String? {
        days[Self.weekday(of: date, calendar: calendar)]
    }

    /// Nächster geplanter Tag ab `date` (heute eingeschlossen) mit vorhandener Routine.
    func next(from date: Date, existing: Set<String>, calendar: Calendar = .current) -> (offset: Int, name: String)? {
        for offset in 0..<7 {
            guard let d = calendar.date(byAdding: .day, value: offset, to: date),
                  let name = routineToken(on: d, calendar: calendar), existing.contains(name) else { continue }
            return (offset, name)
        }
        return nil
    }

    static func load(_ defaults: UserDefaults = .standard) -> TrainingPlan {
        guard let data = defaults.data(forKey: storageKey), let plan = try? JSONDecoder().decode(TrainingPlan.self, from: data) else { return TrainingPlan() }
        return plan
    }

    func save(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.storageKey) }
    }

    static let weekdayNames = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
}
