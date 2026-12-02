import Foundation
import UserNotifications

/// Der Timer aus dem Coach: eine lokale Mitteilung nach X Minuten. Die Erlaubnis wird erst jetzt erfragt.
enum QuickTimer {
    static let identifierPrefix = "forma.coach.timer."

    static func schedule(minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "Timer"
        content.body = "Dein Timer ist abgelaufen."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifierPrefix + UUID().uuidString, content: content, trigger: trigger))
    }
}
