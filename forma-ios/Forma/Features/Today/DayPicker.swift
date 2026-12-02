import SwiftUI

/// Woher Today das Tagesbild eines Tages nimmt. Heute liefert der `DataHub` die letzten Tage;
/// das gespeicherte Tagesbild (`DaySnapshot`, forma-healthage) kann dieses Protokoll später ersetzen.
protocol DayImageSource {
    /// Werte des Tages, `nil` wenn für ihn nichts gespeichert ist.
    func metrics(on day: Date) -> DayMetrics?
    /// Ältester Tag, den man wählen kann.
    var oldest: Date? { get }
}

struct HubDayImages: DayImageSource {
    let days: [DayMetrics]
    var calendar: Calendar = .forma

    func metrics(on day: Date) -> DayMetrics? {
        let start = calendar.startOfDay(for: day)
        return days.last { calendar.startOfDay(for: $0.date) == start }
    }

    var oldest: Date? { days.map { calendar.startOfDay(for: $0.date) }.min() }
}

/// Auswahlregeln fürs Wischen zwischen Tagen: ein Tag zwischen dem ältesten Bild und heute. `nil` heißt „heute“.
enum DayPickerRules {
    /// Der gezeigte Tag, begrenzt auf `oldest...today`.
    static func shown(_ selection: Date?, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date {
        let today = calendar.startOfDay(for: today)
        guard let selection else { return today }
        let low = min(calendar.startOfDay(for: oldest), today)
        return min(max(calendar.startOfDay(for: selection), low), today)
    }

    /// Einen Tag zurück oder vor; `nil`, wenn das Ergebnis heute ist.
    static func step(_ selection: Date?, by days: Int, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date? {
        let current = shown(selection, today: today, oldest: oldest, calendar: calendar)
        let next = calendar.date(byAdding: .day, value: days, to: current) ?? current
        return normalized(next, today: today, oldest: oldest, calendar: calendar)
    }

    /// Gewählter Tag als Auswahl: heute wird zu `nil`.
    static func normalized(_ day: Date, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date? {
        let value = shown(day, today: today, oldest: oldest, calendar: calendar)
        return value == calendar.startOfDay(for: today) ? nil : value
    }

    static func canGoBack(_ selection: Date?, today: Date, oldest: Date, calendar: Calendar = .forma) -> Bool {
        shown(selection, today: today, oldest: oldest, calendar: calendar) > calendar.startOfDay(for: oldest)
    }

    static func title(for day: Date, today: Date, calendar: Calendar = .forma) -> String {
        let start = calendar.startOfDay(for: day)
        let current = calendar.startOfDay(for: today)
        if start == current { return "Heute" }
        if calendar.date(byAdding: .day, value: -1, to: current) == start { return "Gestern" }
        return start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }

    /// Wisch nach rechts = Vortag (-1), nach links = nächster Tag (+1); `nil`, wenn die Geste kaum waagerecht ist.
    static func swipeStep(dx: CGFloat, dy: CGFloat) -> Int? {
        guard abs(dx) >= 60, abs(dx) > 2 * abs(dy) else { return nil }
        return dx > 0 ? -1 : 1
    }
}
