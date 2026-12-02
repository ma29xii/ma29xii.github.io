import Foundation

/// Schlafbedarf nach Alter und Komfortfenster für die Bettzeit. Richtwerte, keine Diagnose.
/// Quellen und Evidenzstufen: reviews/konzept/07-studien.md, A und C.
enum SleepRequirement {
    /// Empfohlene Schlafdauer je Altersgruppe in Stunden. National Sleep Foundation (Hirshkowitz et al. 2015, Sleep Health 1:40–43,
    /// PMID 29073412); Erwachsene ab 18 stützt auch AASM/SRS (Watson et al. 2015, Sleep 38:843–844, PMID 26039963: mindestens 7 h).
    static func range(age: Double?) -> ClosedRange<Double> {
        guard let age, age.isFinite, age >= 0 else { return 7...9 }
        switch age {
        case ..<1: return 12...15
        case ..<3: return 11...14
        case ..<6: return 10...13
        case ..<14: return 9...11
        case ..<18: return 8...10
        case ..<65: return 7...9
        default: return 7...8
        }
    }

    /// Mitte des empfohlenen Bereichs; unbekanntes Alter wie Erwachsene (8 h).
    static func baseNeed(age: Double?) -> TimeInterval {
        let r = range(age: age)
        return (r.lowerBound + r.upperBound) / 2 * 3600
    }

    static func rangeText(age: Double?) -> String {
        let r = range(age: age)
        return "\(Int(r.lowerBound))–\(Int(r.upperBound)) h"
    }

    static let explanation = """
    Der Richtwert für dein Alter stammt von der National Sleep Foundation und der AASM (Erwachsene: mindestens 7 Stunden). \
    Dein persönlicher Bedarf kann abweichen. Health zeigt deshalb einen Bereich und rechnet mit seiner Mitte, \
    dazu kommen Belastung und Schlafschuld als Schätzung. Das ist keine Diagnose.
    """

    // MARK: Komfortfenster

    /// Bettzeit ±15 Minuten statt einer scharfen Uhrzeit (Priorität bleibt: Bedarf erreichen und regelmäßig bleiben, ±30 min).
    static let comfortMargin: TimeInterval = 15 * 60

    static func comfortWindow(bed: Date) -> ClosedRange<Date> {
        bed.addingTimeInterval(-comfortMargin)...bed.addingTimeInterval(comfortMargin)
    }

    /// 90-Minuten-Zyklen nur als Komfortfunktion: Bettzeiten für 4, 5 oder 6 Zyklen vor der Weckzeit (Zyklus 95 min, Einschlafen 15 min).
    /// HEURISTIK: Die Zykluslänge schwankt je Person und Nacht (Median etwa 96 min, Cajochen 2023); kein Aufwachen „am Zyklusende“.
    static let cycleLength: TimeInterval = 95 * 60
    static let fallAsleepLatency: TimeInterval = 15 * 60

    static func cycleBedtimes(wake: Date, cycles: [Int] = [4, 5, 6]) -> [(cycles: Int, window: ClosedRange<Date>)] {
        cycles.map { n in
            (n, comfortWindow(bed: wake.addingTimeInterval(-fallAsleepLatency - Double(n) * cycleLength)))
        }
    }

    static let comfortExplanation = """
    Die Bettzeit ist ein Fenster von 15 Minuten vor bis 15 Minuten nach der Zeit, die dein Schlafbedarf ergibt. \
    Die Zyklus-Zeiten rechnen mit Zyklen von etwa 95 Minuten; wie lang ein Zyklus bei dir ist, schwankt. \
    Wichtiger als ein Zyklusende ist, dass du genug schläfst und regelmäßig zu ähnlichen Zeiten ins Bett gehst.
    """
}
