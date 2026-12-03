import Foundation

/// Koffein und Alkohol des heutigen Tages gegen die geplante Bettzeit (Schlafplan). Wellness-Hinweis, keine medizinische Aussage.
/// Koffein: `Caffeine` (HWZ 5 h, Rest ≤ 33 mg beim Zubettgehen; Gardiner et al. 2023, Sleep Med Rev, PMID 36870101).
/// Alkohol: die Mindestzeit vor dem Schlafen ist eine HEURISTIK der App (nicht aus einer Studie abgeleitet); belegt ist nur, dass
/// Alkohol die Erholung im Schlaf drückt (Pietilä et al. 2018, JMIR Ment Health 5(1):e23, PMID 29549064).
struct SleepEvening: Equatable, Sendable {
    struct CaffeineLine: Equatable, Sendable {
        /// Restkoffein zur Bettzeit in mg.
        let atBedtime: Double
        /// Letzter sinnvoller Zeitpunkt für eine weitere Tasse; `nil`, wenn schon zur Bettzeit zu viel übrig ist.
        let latestCup: Date?
        var isOverLimit: Bool { atBedtime > Caffeine.bedtimeLimitMg }
    }

    struct AlcoholLine: Equatable, Sendable {
        let grams: Double
        let lastDrink: Date
        /// Stunden vom letzten Getränk bis zur Bettzeit (negativ = Getränk nach der Bettzeit).
        let hoursBeforeBed: Double
        var isTooClose: Bool { hoursBeforeBed < SleepEvening.alcoholLeadHours }
    }

    let caffeine: CaffeineLine?
    let alcohol: AlcoholLine?

    /// HEURISTIK: Zwischen letztem Alkohol und Schlaf sollten mindestens drei Stunden liegen.
    static let alcoholLeadHours = 3.0
    /// Nur Einträge der letzten 24 Stunden zählen für „heute Abend“.
    static let lookback: TimeInterval = 24 * 3600

    /// `nil`, wenn es weder Koffein noch Alkohol zu zeigen gibt oder die Bettzeit schon vorbei ist.
    static func make(caffeine intakes: [Caffeine.Intake], alcohol drinks: [(date: Date, grams: Double)],
                     bed: Date, now: Date = .now) -> SleepEvening? {
        guard bed > now else { return nil }
        let recent = intakes.filter { $0.time <= now && now.timeIntervalSince($0.time) <= lookback && $0.milligrams > 0 }
        var caffeineLine: CaffeineLine?
        if !recent.isEmpty {
            let left = Caffeine.remaining(recent, at: bed)
            let latest = left > Caffeine.bedtimeLimitMg ? nil
                : Caffeine.latestTime(milligrams: CaffeineKind.cup.milligrams + left, bedtime: bed)
            caffeineLine = CaffeineLine(atBedtime: left, latestCup: latest)
        }
        let alcoholToday = drinks.filter { $0.date <= now && now.timeIntervalSince($0.date) <= lookback && $0.grams.isFinite && $0.grams > 0 }
        var alcoholLine: AlcoholLine?
        if let last = alcoholToday.map(\.date).max() {
            alcoholLine = AlcoholLine(grams: alcoholToday.reduce(0) { $0 + $1.grams }, lastDrink: last,
                                      hoursBeforeBed: bed.timeIntervalSince(last) / 3600)
        }
        guard caffeineLine != nil || alcoholLine != nil else { return nil }
        return SleepEvening(caffeine: caffeineLine, alcohol: alcoholLine)
    }

    // Quellen: Koffein siehe `Caffeine.explanation`, Alkohol siehe `Alcohol.explanation`. Dass zwischen letztem Alkohol
    // und Schlaf mindestens drei Stunden liegen sollten (`alcoholLeadHours`), ist eine Annahme der App, nicht an Daten geprüft.
}
