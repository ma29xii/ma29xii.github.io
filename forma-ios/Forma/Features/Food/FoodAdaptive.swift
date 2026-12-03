import Foundation

/// Adaptiver Energiebedarf nach dem Prinzip „Energiebilanz“ (wie bei MacroFactor):
/// Bedarf = durchschnittliche Aufnahme − Gewichtstrend × 7.700 kcal je kg (Hall et al., 2012, DOI 10.1016/S0140-6736(11)60812-X).
/// Das Gewicht wird exponentiell geglättet, damit Wasser und Tagesschwankungen nicht den Bedarf verschieben.
enum FoodAdaptive {
    static let kcalPerKg = 7_700.0
    static let windowDays = 21
    static let minimumLoggedDays = 10
    static let minimumWeighIns = 6
    static let minimumSpanDays = 14
    /// Tage mit weniger erfassten kcal gelten als nicht (vollständig) erfasst.
    static let minimumDayKcal = 800.0
    static let smoothing = 0.2
    static let bounds = 1_200.0...5_000.0

    struct Estimate: Equatable, Sendable {
        let tdee: Double
        /// Geglätteter Gewichtstrend in kg pro Woche (negativ = abnehmend).
        let weeklyChangeKg: Double
        let averageIntake: Double
        let loggedDays: Int
        let weighIns: Int
    }

    /// Fehlende Daten: wie viel noch fehlt, für die Anzeige „x von y Tagen“.
    struct Progress: Equatable, Sendable {
        let loggedDays: Int
        let weighIns: Int
        let spanDays: Int
    }

    static func progress(weights: [(date: Date, kg: Double)], intake: [(day: Date, kcal: Double)],
                         now: Date = .now, calendar: Calendar = .forma) -> Progress {
        let window = windowStart(now: now, calendar: calendar)
        let end = calendar.startOfDay(for: now)
        let days = Set(dayTotals(intake, from: window, to: end, calendar: calendar).keys)
        let w = weights.filter { $0.kg.isFinite && $0.kg > 0 && $0.date >= window && $0.date < end }.sorted { $0.date < $1.date }
        let span = (w.first.flatMap { first in w.last.map { calendar.dateComponents([.day], from: first.date, to: $0.date).day ?? 0 } }) ?? 0
        return Progress(loggedDays: days.count, weighIns: w.count, spanDays: span)
    }

    static func estimate(weights: [(date: Date, kg: Double)], intake: [(day: Date, kcal: Double)],
                         now: Date = .now, calendar: Calendar = .forma) -> Estimate? {
        let window = windowStart(now: now, calendar: calendar)
        let end = calendar.startOfDay(for: now)
        let totals = dayTotals(intake, from: window, to: end, calendar: calendar)
        let valid = weights.filter { $0.kg.isFinite && $0.kg > 0 && $0.date >= window && $0.date < end }.sorted { $0.date < $1.date }
        guard totals.count >= minimumLoggedDays, valid.count >= minimumWeighIns,
              let first = valid.first, let last = valid.last else { return nil }
        let span = calendar.dateComponents([.day], from: calendar.startOfDay(for: first.date), to: calendar.startOfDay(for: last.date)).day ?? 0
        guard span >= minimumSpanDays else { return nil }

        // Geglätteter Trend je Wiegung; pro Tag gilt der letzte Wert des Tages.
        var trend = first.kg
        var points: [(date: Date, kg: Double)] = []
        for item in valid {
            trend += smoothing * (item.kg - trend)
            points.append((item.date, trend))
        }
        guard let start = points.first, let finish = points.last else { return nil }
        let days = max(1, finish.date.timeIntervalSince(start.date) / 86_400)
        let perDay = (finish.kg - start.kg) / days
        let average = totals.values.reduce(0, +) / Double(totals.count)
        let tdee = average - perDay * kcalPerKg
        guard bounds.contains(tdee) else { return nil }
        return Estimate(tdee: tdee, weeklyChangeKg: perDay * 7, averageIntake: average,
                        loggedDays: totals.count, weighIns: valid.count)
    }

    /// Geglätteter Gewichtsverlauf (gleiche Glättung wie in der Bedarfsrechnung), aufsteigend nach Datum.
    nonisolated static func trendSeries(_ weights: [(date: Date, kg: Double)]) -> [(date: Date, kg: Double)] {
        let sorted = weights.filter { $0.kg.isFinite && $0.kg > 0 }.sorted { $0.date < $1.date }
        guard var trend = sorted.first?.kg else { return [] }
        return sorted.map { item in
            trend += smoothing * (item.kg - trend)
            return (date: item.date, kg: trend)
        }
    }

    /// Eigene Wiegungen (Waage, manuell) und Apple Health gemischt; pro Tag gewinnt die eigene Wiegung.
    static func merged(manual: [(date: Date, kg: Double)], healthKit: [(date: Date, kg: Double)],
                       calendar: Calendar = .forma) -> [(date: Date, kg: Double)] {
        let own = Set(manual.map { calendar.startOfDay(for: $0.date) })
        return manual + healthKit.filter { !own.contains(calendar.startOfDay(for: $0.date)) }
    }

    /// Tagesziel aus Bedarf und gewünschter Wochenänderung (kg; negativ = abnehmen), auf 10 kcal gerundet.
    static func target(tdee: Double, weeklyGoalKg: Double) -> Double {
        let raw = tdee + weeklyGoalKg * kcalPerKg / 7
        return (max(bounds.lowerBound, raw) / 10).rounded() * 10
    }

    /// Das Ziel darf höchstens einmal pro Woche angepasst werden.
    static func canApply(lastApplied: Date?, now: Date = .now) -> Bool {
        guard let lastApplied else { return true }
        return now.timeIntervalSince(lastApplied) >= 7 * 86_400
    }

    private static func windowStart(now: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: -windowDays, to: calendar.startOfDay(for: now)) ?? now
    }

    /// Summe je vollständig erfasstem Tag in [from, to).
    private static func dayTotals(_ intake: [(day: Date, kcal: Double)], from: Date, to: Date,
                                  calendar: Calendar) -> [Date: Double] {
        var sums: [Date: Double] = [:]
        for item in intake where item.kcal.isFinite && item.day >= from && item.day < to {
            sums[calendar.startOfDay(for: item.day), default: 0] += item.kcal
        }
        return sums.filter { $0.value >= minimumDayKcal }
    }
}

extension FoodSettings {
    /// Angepasstes Kalorienziel; 0 = aus, dann gilt die Rechnung aus Profil und Aktivität.
    static let adaptiveTargetKey = "forma.food.adaptive.target"
    static let adaptiveAppliedKey = "forma.food.adaptive.appliedAt"
    /// Gewünschte Gewichtsänderung pro Woche in kg (negativ = abnehmen).
    static let weeklyGoalKey = "forma.food.adaptive.weeklyKg"
}
