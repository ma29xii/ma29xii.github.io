import Foundation

/// Eigener Vergleich: Nächte nach Alkohol gegen Nächte ohne (Ruhepuls, HRV). Beobachtung, kein Beweis, keine Kausalität.
/// Hintergrund: Pietilä et al. 2018, JMIR Ment Health 5(1):e23 (PMID 29549064) – Alkohol senkt die Erholungswerte dosisabhängig.
/// Die Mindestzahlen (3 Alkoholnächte, 7 Vergleichsnächte) sind HEURISTIK.
enum AlcoholEffect {
    struct Result: Equatable, Sendable {
        /// Differenz Alkoholnächte minus Vergleichsnächte; `nil`, wenn ein Wert fehlt.
        let restingHRDelta: Double?
        /// Relative HRV-Änderung (−0,12 = 12 % niedriger).
        let hrvChange: Double?
        let alcoholNights: Int
        let otherNights: Int
        /// Bestes Wort für die Richtung: Es zeigt nur an, wenn beide Werte in Warnrichtung liegen.
        var showsEffect: Bool { (restingHRDelta ?? 0) > 0.5 || (hrvChange ?? 0) < -0.03 }
    }

    static let minimumAlcoholNights = 3
    static let minimumOtherNights = 7

    /// `alcoholByDay`: Gramm je Kalendertag (Start des Tages). Die Nacht nach Tag d steht in `days` unter d + 1.
    static func evaluate(days: [DayMetrics], alcoholByDay: [Date: Double], calendar: Calendar = .forma) -> Result? {
        var withAlcohol: [DayMetrics] = [], without: [DayMetrics] = []
        for day in days {
            let start = calendar.startOfDay(for: day.date)
            let before = start.adding(days: -1)
            guard days.contains(where: { calendar.isDate($0.date, inSameDayAs: before) }) || alcoholByDay[before] != nil else { continue }
            if (alcoholByDay[before] ?? 0) > 0 { withAlcohol.append(day) } else { without.append(day) }
        }
        guard withAlcohol.count >= minimumAlcoholNights, without.count >= minimumOtherNights else { return nil }
        func mean(_ list: [DayMetrics], _ value: (DayMetrics) -> Double?) -> Double? {
            let values = list.compactMap(value).filter { $0.isFinite && $0 > 0 }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        var hr: Double?, hrv: Double?
        if let a = mean(withAlcohol, { $0.restingHR }), let b = mean(without, { $0.restingHR }) { hr = a - b }
        if let a = mean(withAlcohol, { $0.hrv }), let b = mean(without, { $0.hrv }) { hrv = (a - b) / b }
        guard hr != nil || hrv != nil else { return nil }
        return Result(restingHRDelta: hr, hrvChange: hrv, alcoholNights: withAlcohol.count, otherNights: without.count)
    }

    static let explanation = Alcohol.explanation + " Verglichen werden deine Nächte nach einem Tag mit Alkohol gegen die übrigen Nächte. Mindestens 3 Alkoholnächte und 7 andere sind nötig."
}
