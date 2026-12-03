import Foundation

/// Von Hand eingetragene Nickerchen (F02), Sekunden pro Tag. Zählt wie ein gemessenes Nickerchen
/// (`ScoreEngine.napCredit`: ab 10 Minuten zur Hälfte, höchstens 45 Minuten Gutschrift pro Tag).
enum NapStore {
    static let key = "forma.naps.manual"
    /// Auswahl im Eintragen-Dialog, in Minuten.
    static let choices = [20, 30, 45, 60]

    static func stamp(_ day: Date, calendar: Calendar = .forma) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func load(in defaults: UserDefaults = .standard) -> [String: TimeInterval] {
        (defaults.dictionary(forKey: key) as? [String: Double]) ?? [:]
    }

    /// `nil` oder 0 entfernt den Eintrag. Es bleiben die letzten 60 Tage.
    static func set(_ seconds: TimeInterval?, on day: Date, in defaults: UserDefaults = .standard,
                    now: Date = .now, calendar: Calendar = .forma) -> [String: TimeInterval] {
        var all = load(in: defaults)
        if let seconds, seconds.isFinite, seconds > 0 {
            all[stamp(day, calendar: calendar)] = min(seconds, 6 * 3600)
        } else {
            all[stamp(day, calendar: calendar)] = nil
        }
        let oldest = stamp(calendar.date(byAdding: .day, value: -60, to: now) ?? now, calendar: calendar)
        all = all.filter { $0.key >= oldest }
        defaults.set(all, forKey: key)
        return all
    }

    static let explanation = """
    Ein kurzes Nickerchen hilft gegen Müdigkeit (Milner & Cote 2009, Brooks & Lack 2006), ersetzt aber keine Nacht. \
    Deshalb senkt es deinen Schlafbedarf nicht. Es zählt nur in der Schlafschuld mit: ab 10 Minuten zur Hälfte, \
    höchstens 45 Minuten pro Tag. Das ist eine Heuristik, keine geprüfte Formel. Messungen aus Google Health zählen genauso, \
    ein Eintrag von dir und eine Messung am selben Tag werden nicht addiert, es gilt der größere Wert.
    """
}
