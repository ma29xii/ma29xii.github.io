import EventKit
import Foundation

/// Erster Kalendertermin nach der Bettzeit, für `WakeAdvisor`. Liest nur die Startzeit, nie Titel oder Inhalte.
extension CalendarBusy {
    static var hasFullAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    static var canAsk: Bool { EKEventStore.authorizationStatus(for: .event) == .notDetermined }

    /// Fragt nur nach, wenn die Person es antippt (nie automatisch).
    static func requestAccess() async -> Bool {
        (try? await EKEventStore().requestFullAccessToEvents()) == true
    }

    /// Frühester Start eines Termins (ohne ganztägige) in `from ..< until`; `nil` ohne Freigabe oder ohne Termin.
    static func firstEventStart(from: Date, until: Date) -> Date? {
        guard hasFullAccess, until > from else { return nil }
        let store = EKEventStore()
        return store.events(matching: store.predicateForEvents(withStart: from, end: until, calendars: nil))
            .filter { !$0.isAllDay && $0.startDate >= from }
            .map(\.startDate).min()
    }
}
