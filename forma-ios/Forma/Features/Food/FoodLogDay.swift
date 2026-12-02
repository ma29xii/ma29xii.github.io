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
/// Zustandsautomat mit Anker und Mindestweg: gewechselt wird erst, wenn der Offset `minTravel` vom letzten
/// Extrempunkt in die Gegenrichtung gelaufen ist. Überziehen (negativer Offset) zählt als 0, Zittern und
/// Gummiband am Ende kippen den Zustand nicht.
struct FoodScrollState: Equatable {
    static let minTravel: CGFloat = 24
    static let topZone: CGFloat = 8

    private(set) var visible = false
    private var anchor: CGFloat = 0

    /// Gibt `true` zurück, wenn sich `visible` geändert hat.
    @discardableResult
    mutating func update(offset raw: CGFloat) -> Bool {
        let offset = max(raw, 0)
        let before = visible
        if offset <= Self.topZone {
            visible = false
            anchor = offset
        } else if visible {
            anchor = max(anchor, offset)
            if offset < anchor - Self.minTravel { visible = false; anchor = offset }
        } else {
            anchor = min(anchor, offset)
            if offset > anchor + Self.minTravel { visible = true; anchor = offset }
        }
        return visible != before
    }
}

extension EnvironmentValues {
    /// Rest-kcal des gezeigten Tages (nil, wenn nicht berechenbar); der Speisekarten-Modus ordnet danach.
    @Entry var foodRemainingKcal: Double?
}
