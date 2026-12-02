import SwiftUI

/// Wie der Tag läuft: Aktiv, Urlaub oder Krank. Urlaub und Krank pausieren Ziele, Serie und Hinweise.
/// Die Krank-Erkennung (forma-schlaf) setzt den Modus über `DayModeStore.set`, die Oberfläche tut dasselbe per Hand.
enum DayMode: String, CaseIterable, Identifiable, Sendable {
    case active, vacation, sick

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: "Aktiv"
        case .vacation: "Urlaub"
        case .sick: "Krank"
        }
    }

    var systemImage: String {
        switch self {
        case .active: "figure.walk"
        case .vacation: "sun.max"
        case .sick: "cross.case"
        }
    }

    /// Ziele, Serie und Handlungshinweise ruhen.
    var pausesGoals: Bool { self != .active }

    /// Eine ruhige Zeile für Today; `nil` im Normalfall.
    var note: String? {
        switch self {
        case .active: nil
        case .vacation: "Urlaub: Ziele und Serie ruhen."
        case .sick: "Krank: Ruhe zuerst. Ziele und Serie ruhen."
        }
    }
}

/// Verlauf der Moduswechsel. Der Modus eines Tages ist der letzte Wechsel an oder vor diesem Tag,
/// so bleibt eine Serie über Urlaubstage hinweg erhalten.
struct DayModeLog: Equatable, Sendable {
    struct Switch: Equatable, Sendable {
        let day: Date
        let mode: DayMode
    }

    private(set) var switches: [Switch] = []

    func mode(on day: Date, calendar: Calendar = .forma) -> DayMode {
        let start = calendar.startOfDay(for: day)
        return switches.last { $0.day <= start }?.mode ?? .active
    }

    /// Setzt den Modus ab `day`; spätere Wechsel entfallen, ein Wechsel am selben Tag wird ersetzt.
    mutating func set(_ mode: DayMode, on day: Date, calendar: Calendar = .forma) {
        let start = calendar.startOfDay(for: day)
        switches.removeAll { $0.day >= start }
        if self.mode(on: start, calendar: calendar) != mode { switches.append(Switch(day: start, mode: mode)) }
    }

    /// Tage zwischen `from` und `to` (einschließlich), an denen Ziele ruhen.
    func pausedDays(from: Date, to: Date, calendar: Calendar = .forma) -> Set<Date> {
        var result: Set<Date> = []
        var day = calendar.startOfDay(for: from)
        let end = calendar.startOfDay(for: to)
        while day <= end {
            if mode(on: day, calendar: calendar).pausesGoals { result.insert(day) }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    // MARK: Speichern als Text („2026-11-20:vacation,2026-11-27:active“)

    private static func formatter(_ calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    func encoded(calendar: Calendar = .forma) -> String {
        let formatter = Self.formatter(calendar)
        return switches.map { "\(formatter.string(from: $0.day)):\($0.mode.rawValue)" }.joined(separator: ",")
    }

    init() {}

    init(encoded: String, calendar: Calendar = .forma) {
        let formatter = Self.formatter(calendar)
        switches = encoded.split(separator: ",").compactMap { part in
            let pair = part.split(separator: ":")
            guard pair.count == 2, let day = formatter.date(from: String(pair[0])),
                  let mode = DayMode(rawValue: String(pair[1])) else { return nil }
            return Switch(day: day, mode: mode)
        }.sorted { $0.day < $1.day }
    }
}

enum DayModeStore {
    static let key = "forma.daymode.log"

    static func load(in defaults: UserDefaults = .standard, calendar: Calendar = .forma) -> DayModeLog {
        DayModeLog(encoded: defaults.string(forKey: key) ?? "", calendar: calendar)
    }

    static func set(_ mode: DayMode, on day: Date = .now, in defaults: UserDefaults = .standard,
                    calendar: Calendar = .forma) {
        var log = load(in: defaults, calendar: calendar)
        log.set(mode, on: day, calendar: calendar)
        defaults.set(log.encoded(calendar: calendar), forKey: key)
    }
}

/// Schalter Aktiv / Urlaub / Krank. Gleich im Today-Kopf und in den Einstellungen.
struct DayModePicker: View {
    @AppStorage(DayModeStore.key) private var stored = ""

    private var log: DayModeLog { DayModeLog(encoded: stored) }

    var body: some View {
        let current = log.mode(on: .now)
        Picker("Modus", selection: Binding(get: { current }, set: { DayModeStore.set($0) })) {
            ForEach(DayMode.allCases) { mode in
                Label(mode.title, systemImage: mode.systemImage).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("daymode.picker")
    }
}
