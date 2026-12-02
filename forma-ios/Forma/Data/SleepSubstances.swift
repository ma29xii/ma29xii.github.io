import Foundation

/// Koffein und Alkohol in Bezug zum Schlaf. Reine Rechenkerne ohne Oberfläche. Wellness-Hinweise, keine medizinische Aussage.
/// Quellen und Evidenzstufen: reviews/konzept/07-studien.md, I und J.
enum Caffeine {
    /// Halbwertszeit im Mittel 5 Stunden, individuell etwa 3 bis 8 Stunden (Blanchard & Sawers 1983, Eur J Clin Pharmacol 24:93–98,
    /// PMID 6832208; Nehlig 2018, Pharmacol Rev 70:384–411, PMID 29514871). [Richtwert]
    static let defaultHalfLife: TimeInterval = 5 * 3600
    static let halfLifeRange: ClosedRange<TimeInterval> = (3 * 3600)...(8 * 3600)
    /// Restkoffein beim Zubettgehen, ab dem der Schlaf messbar leidet. HEURISTIK: aus zwei Punkten der Meta-Analyse von
    /// Gardiner et al. 2023, Sleep Med Rev (PMID 36870101) abgeleitet (Kaffee 107 mg ≥ 8,8 h, Pre-Workout 217,5 mg ≥ 13,2 h vor dem Schlafen).
    static let bedtimeLimitMg = 33.0
    /// Tageshöchstmenge für Erwachsene (EFSA 2015): 400 mg, einzelne Dosis bis 200 mg.
    static let dailyLimitMg = 400.0

    struct Intake: Equatable, Sendable {
        let time: Date
        let milligrams: Double
    }

    private static func clampedHalfLife(_ value: TimeInterval) -> TimeInterval {
        value.isFinite ? min(halfLifeRange.upperBound, max(halfLifeRange.lowerBound, value)) : defaultHalfLife
    }

    /// Restkoffein in mg zum Zeitpunkt `time` (Einkompartimentmodell, Aufnahme vernachlässigt).
    static func remaining(_ intakes: [Intake], at time: Date, halfLife: TimeInterval = defaultHalfLife) -> Double {
        let half = clampedHalfLife(halfLife)
        return intakes.reduce(0) { total, intake in
            let elapsed = time.timeIntervalSince(intake.time)
            guard elapsed >= 0, intake.milligrams.isFinite, intake.milligrams > 0 else { return total }
            return total + intake.milligrams * pow(0.5, elapsed / half)
        }
    }

    /// Wie lange vor dem Zubettgehen die Dosis spätestens getrunken sein sollte, damit höchstens `bedtimeLimitMg` übrig sind.
    static func cutoff(milligrams: Double, halfLife: TimeInterval = defaultHalfLife) -> TimeInterval {
        guard milligrams.isFinite, milligrams > bedtimeLimitMg else { return 0 }
        return clampedHalfLife(halfLife) * log2(milligrams / bedtimeLimitMg)
    }

    /// Letzter sinnvoller Zeitpunkt für eine Dosis bei gegebener Schlafenszeit.
    static func latestTime(milligrams: Double, bedtime: Date, halfLife: TimeInterval = defaultHalfLife) -> Date {
        bedtime.addingTimeInterval(-cutoff(milligrams: milligrams, halfLife: halfLife))
    }

    static let explanation = """
    Koffein bleibt im Schnitt etwa 5 Stunden halb im Körper, bei dir können es 3 bis 8 sein. \
    Der Zeitpunkt ist so gerechnet, dass beim Zubettgehen höchstens rund 33 mg übrig sind (Rechenmodell nach einer Meta-Analyse, Gardiner 2023). \
    Das ist ein Richtwert, keine Garantie. Bei Schwangerschaft oder Herzerkrankung frag eine Ärztin oder einen Arzt.
    """
}

enum Alcohol {
    enum DoseClass: Sendable {
        case low, medium, high

        var title: String {
            switch self {
            case .low: "Niedrig"
            case .medium: "Mittel"
            case .high: "Hoch"
            }
        }
    }

    /// Dosisklassen nach Pietilä et al. 2018, JMIR Ment Health 5(1):e23 (PMID 29549064): bis 0,25 / bis 0,75 / über 0,75 g je kg Körpergewicht.
    static func doseClass(grams: Double, bodyWeightKg: Double) -> DoseClass? {
        guard grams.isFinite, grams >= 0, bodyWeightKg.isFinite, bodyWeightKg > 0 else { return nil }
        let dose = grams / bodyWeightKg
        if dose <= 0.25 { return .low }
        if dose <= 0.75 { return .medium }
        return .high
    }

    static let explanation = """
    Alkohol drückt bei den meisten Menschen die Erholung im Schlaf, schon bei kleinen Mengen (Studie mit 4.098 Personen, Pietilä 2018). \
    Dein eigener Vergleich ist eine Beobachtung, kein Beweis. Es gibt keine unbedenkliche Menge; das hier ist keine Aussage zur Fahrtüchtigkeit.
    """
}

/// HRV: Apple Health liefert SDNN, Garmin, Oura und Polar liefern RMSSD. Beide dürfen nicht in einer Baseline gemischt werden
/// (07-studien.md, F). `DayMetrics.hrv` trägt die Quelle in `origins`; hier steht nur der Hinweistext.
enum HRVMetric {
    static let note = "Die HRV hängt von der Quelle ab: Apple misst SDNN, viele andere Geräte RMSSD. Werte verschiedener Quellen sind nicht vergleichbar, darum rechnet Health pro Gerät."
}
