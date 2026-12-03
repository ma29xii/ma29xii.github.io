import Foundation
import UserNotifications

/// Erinnerung ans Eintragen: zu den Hauptmahlzeiten, nur wenn die Mahlzeit noch leer ist.
enum FoodMealReminder {
    static let enabledKey = "forma.food.mealReminders"
    static let prefix = "forma.food.meal."

    struct Slot: Equatable, Sendable {
        let meal: FoodMeal
        let date: Date
    }

    nonisolated private static func time(_ meal: FoodMeal) -> (hour: Int, minute: Int)? {
        switch meal {
        case .breakfast: (hour: 8, minute: 30)
        case .lunch: (hour: 12, minute: 30)
        case .dinner: (hour: 18, minute: 30)
        case .snack: nil
        }
    }

    /// Heute und morgen; heute ohne Mahlzeiten, die schon Einträge haben, und ohne Zeiten in der nächsten Minute.
    nonisolated static func plan(now: Date, logged: Set<FoodMeal>, calendar: Calendar) -> [Slot] {
        let today = calendar.startOfDay(for: now)
        var slots: [Slot] = []
        for offset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for meal in FoodMeal.allCases {
                guard let clock = time(meal),
                      let date = calendar.date(bySettingHour: clock.hour, minute: clock.minute, second: 0, of: day),
                      date > now.addingTimeInterval(60) else { continue }
                if offset == 0, logged.contains(meal) { continue }
                slots.append(Slot(meal: meal, date: date))
            }
        }
        return slots
    }
}

@MainActor
enum FoodMealReminderCenter {
    /// Ersetzt alle geplanten Essens-Erinnerungen durch den aktuellen Plan; ohne Freigabe oder bei „aus“ bleibt nichts übrig.
    static func refresh(enabled: Bool, logged: Set<FoodMeal>, now: Date = .now, calendar: Calendar = .forma) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(FoodMealReminder.prefix) })
        let status = await center.notificationSettings().authorizationStatus
        guard enabled, status == .authorized || status == .provisional else { return }
        for slot in FoodMealReminder.plan(now: now, logged: logged, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = slot.meal.title
            content.body = "Trag ein, was du gegessen hast."
            content.threadIdentifier = "food.meal"
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: slot.date)
            let id = FoodMealReminder.prefix + "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)." + slot.meal.rawValue
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
