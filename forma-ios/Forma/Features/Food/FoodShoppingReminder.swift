import Foundation
import Observation
import UserNotifications

/// Wöchentliche Erinnerung „Wann gehst du einkaufen?“: Wochentag und Uhrzeit wählt der Nutzer, ein Tipp öffnet die Liste.
enum FoodShoppingReminder {
    static let enabledKey = "forma.food.shopping.enabled"
    static let weekdayKey = "forma.food.shopping.weekday"
    static let minutesKey = "forma.food.shopping.minutes"
    static let category = "forma.food.shopping"
    static let identifier = "forma.food.shopping.weekly"

    /// Samstag, 10:00 Uhr.
    static let defaultWeekday = 7
    static let defaultMinutes = 10 * 60

    /// Kalender-Wochentage in Anzeige-Reihenfolge (Montag zuerst).
    static let weekdays: [(day: Int, name: String)] = [
        (2, "Montag"), (3, "Dienstag"), (4, "Mittwoch"), (5, "Donnerstag"), (6, "Freitag"), (7, "Samstag"), (1, "Sonntag")
    ]

    nonisolated static func clampWeekday(_ value: Int) -> Int { (1...7).contains(value) ? value : defaultWeekday }
    nonisolated static func clampMinutes(_ value: Int) -> Int { (0..<24 * 60).contains(value) ? value : defaultMinutes }

    /// Wiederholt sich jede Woche zur gewählten Zeit.
    nonisolated static func components(weekday: Int, minutes: Int) -> DateComponents {
        let minutes = clampMinutes(minutes)
        return DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: clampWeekday(weekday))
    }

    /// Ersetzt die geplante Erinnerung; ohne Freigabe oder bei „aus“ bleibt keine übrig.
    @MainActor
    static func refresh(enabled: Bool, weekday: Int, minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let status = await center.notificationSettings().authorizationStatus
        guard enabled, status == .authorized || status == .provisional else { return }
        let content = UNMutableNotificationContent()
        content.title = "Zeit zum Einkaufen"
        content.body = "Deine Einkaufsliste ist bereit."
        content.categoryIdentifier = category
        content.threadIdentifier = category
        let trigger = UNCalendarNotificationTrigger(dateMatching: components(weekday: weekday, minutes: minutes), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    /// Für den Mitteilungs-Delegate: gehört der Tipp zu dieser Erinnerung? Dann öffnet er die Liste.
    @MainActor
    @discardableResult
    static func handle(_ response: UNNotificationResponse) -> Bool {
        guard response.notification.request.content.categoryIdentifier == category else { return false }
        FoodShoppingRoute.shared.request()
        return true
    }
}

/// Merkt, dass die Einkaufsliste geöffnet werden soll; der Food-Tab holt sich das ab.
@MainActor
@Observable
final class FoodShoppingRoute {
    static let shared = FoodShoppingRoute()
    private(set) var requested = false

    func request() { requested = true }
    func consume() { requested = false }
}
