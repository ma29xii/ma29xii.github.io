import Foundation
import UserNotifications

/// Der Atem-Knopf bei einer Stress-Spitze: eine Mitteilung mit der Aktion „Atmen“. Ein Tipp öffnet die Atemübung.
/// Das Signal (wann eine Spitze vorliegt) liefert die Stress-Erkennung; hier steht nur Mitteilung und Einstieg.
enum BreathNudge {
    static let category = "forma.breath.nudge"
    static let action = "forma.breath.start"
    static let identifier = "forma.breath.nudge"
    /// Höchstens eine Mitteilung pro Stunde, sonst wird aus Hilfe Lärm.
    static let cooldown: TimeInterval = 3600
    private static let lastKey = "forma.breath.lastNudge"

    static func mayNotify(now: Date, last: Date?) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= cooldown
    }

    /// Meldet die Kategorie an. Beim App-Start aufrufen.
    static func register() {
        let start = UNNotificationAction(identifier: action, title: "Atmen", options: [.foreground])
        let category = UNNotificationCategory(identifier: category, actions: [start], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
        UNUserNotificationCenter.current().delegate = BreathNudgeDelegate.shared
    }

    /// Prüft den Stressverlauf und meldet bei einer Spitze. Aufrufen, sobald der Verlauf neu geladen ist (App offen oder Abruf im Hintergrund).
    static func check(slots: [StressSlot], now: Date = .now, defaults: UserDefaults = .standard) async {
        let last = defaults.object(forKey: lastKey) as? Date
        guard StressSpike.detect(slots: slots, now: now, lastNotified: last) else { return }
        await notify(now: now, defaults: defaults)
    }

    /// Zeigt den Hinweis, wenn die Erlaubnis da ist und die letzte Mitteilung lange genug her ist. Fragt nie selbst nach.
    static func notify(now: Date = .now, defaults: UserDefaults = .standard) async {
        let last = defaults.object(forKey: lastKey) as? Date
        guard mayNotify(now: now, last: last) else { return }
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        let content = UNMutableNotificationContent()
        content.title = "Kurz durchatmen?"
        content.body = "Dein Stress ist gerade hoch. Eine Minute Atmen hilft."
        content.categoryIdentifier = category
        content.sound = .default
        content.interruptionLevel = .passive
        guard (try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))) != nil else { return }
        defaults.set(now, forKey: lastKey)
    }
}

/// Ein Tipp auf die Mitteilung oder die Aktion öffnet die Atemübung, über denselben Weg wie Siri-Kurzbefehle.
final class BreathNudgeDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = BreathNudgeDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        // Nur Strings über die Actor-Grenze (`UNNotificationResponse` ist nicht Sendable).
        let category = response.notification.request.content.categoryIdentifier
        let identifier = response.notification.request.identifier
        // Die Erinnerung „Kurz gehen?“ braucht keine Aktion: Die App öffnet, mehr nicht (keine Atemübung).
        if identifier == PostMealWalk.kennung { return }
        if await MainActor.run(body: { FoodShoppingReminder.handle(categoryIdentifier: category) }) { return }
        guard response.notification.request.content.categoryIdentifier == BreathNudge.category,
              response.actionIdentifier == BreathNudge.action || response.actionIdentifier == UNNotificationDefaultActionIdentifier
        else { return }
        await MainActor.run { HealthIntentRouter.shared.request(.breathe) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner] }
}
