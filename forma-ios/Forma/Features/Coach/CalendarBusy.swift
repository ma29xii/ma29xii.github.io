import EventKit
import Foundation

/// Liest nur, wie voll die Tage der Woche sind (Minuten mit Terminen). Titel und Inhalte werden nie gelesen oder gespeichert.
enum CalendarBusy {
    /// Fragt erst nach, wenn die Person „Kalender einbeziehen“ wählt. Scheitert alles, kommt `nil` und der Plan bleibt „Basis“.
    static func busyMinutes(weekStart: Date, calendar: Calendar = .forma) async -> [Double]? {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined {
            guard (try? await store.requestFullAccessToEvents()) == true else { return nil }
        } else if status != .fullAccess {
            return nil
        }
        guard let end = calendar.date(byAdding: .day, value: 7, to: weekStart) else { return nil }
        let events = store.events(matching: store.predicateForEvents(withStart: weekStart, end: end, calendars: nil))
        return minutes(of: events.filter { !$0.isAllDay }.map { ($0.startDate, $0.endDate) }, weekStart: weekStart, calendar: calendar)
    }

    /// Verteilt Termine auf sieben Tage ab `weekStart`; Termine über Mitternacht werden aufgeteilt.
    static func minutes(of intervals: [(Date, Date)], weekStart: Date, calendar: Calendar = .forma) -> [Double] {
        (0..<7).map { index in
            guard let dayStart = calendar.date(byAdding: .day, value: index, to: weekStart),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return 0 }
            return intervals.reduce(0) { sum, interval in
                let from = max(interval.0, dayStart), to = min(interval.1, dayEnd)
                return to > from ? sum + to.timeIntervalSince(from) / 60 : sum
            }
        }
    }
}
