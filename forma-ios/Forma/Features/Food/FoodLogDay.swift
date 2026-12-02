import SwiftUI

extension EnvironmentValues {
    /// Der Tag, den Food gerade zeigt; neue Einträge landen dort. `nil` heißt heute.
    @Entry var foodLogDay: Date?
}

enum FoodLogDate {
    /// Zeitpunkt für einen neuen Eintrag: heute jetzt, an einem anderen Tag die aktuelle Uhrzeit auf diesem Tag,
    /// damit die Mahlzeit nach Uhrzeit weiter passt.
    static func timestamp(day: Date?, now: Date = .now, calendar: Calendar = .forma) -> Date {
        guard let day, !calendar.isDate(day, inSameDayAs: now) else { return now }
        let time = calendar.dateComponents([.hour, .minute], from: now)
        return calendar.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: day) ?? day
    }
}

/// Wann die unteren Leisten (Coach-Pille und Erfassen-Feld) im Food-Tab erscheinen:
/// nur beim Runterscrollen, nie ganz oben und nie beim Hochscrollen.
enum FoodScrollBars {
    static let topZone: CGFloat = 8
    static let deadZone: CGFloat = 2

    static func visible(old: CGFloat, new: CGFloat, current: Bool) -> Bool {
        if new <= topZone { return false }
        if new > old + deadZone { return true }
        if new < old - deadZone { return false }
        return current
    }
}

extension EnvironmentValues {
    /// Rest-kcal des gezeigten Tages (nil, wenn nicht berechenbar); der Speisekarten-Modus ordnet danach.
    @Entry var foodRemainingKcal: Double?
}
