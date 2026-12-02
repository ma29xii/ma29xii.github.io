import Foundation

/// Auffälligkeits-Hinweis 2.0 (G11): Abweichung vom EIGENEN Normalbereich, keine Diagnose, keine Krankheitsnennung.
/// Baseline je Messwert: Median und MAD der 28 Tage vor den letzten beiden Nächten (robust gegen Ausreißer, Leys et al. 2013,
/// J Exp Soc Psychol 49:764–766). Tagesindex = Mittel der Abweichungen in Warnrichtung; zusätzlich ein CUSUM (Page 1954).
/// Alle Schwellen (1,5 / 2,5 / k 0,5 / h 4) sind HEURISTIK und nicht kalibriert (reviews/konzept/07-studien.md, D).
/// Hintergrund: Mishra et al. 2020, Nat Biomed Eng 4:1208–1220 (PMID 33208926); Quer et al. 2021, Nat Med 27:73–77
/// (PMID 33122860): Signal vorhanden, aber nur mäßig spezifisch; viele Hinweise sind Fehlalarme.
struct IllnessAssessment: Equatable, Sendable {
    enum Metric: CaseIterable, Sendable {
        case restingHR, hrv, respiratoryRate, skinTemperature

        /// Mindestbreite der robusten Streuung (Boden gegen Überempfindlichkeit bei sehr stabilen Werten).
        var floorSigma: Double {
            switch self {
            case .restingHR: 2.0       // bpm
            case .hrv: 0.10            // ln(ms)
            case .respiratoryRate: 0.5 // Atemzüge/min
            case .skinTemperature: 0.15 // °C
            }
        }
        /// +1: ein höherer Wert ist die Warnrichtung, −1: ein niedrigerer (HRV).
        var direction: Double { self == .hrv ? -1 : 1 }

        func value(in day: DayMetrics) -> Double? {
            let raw: Double?
            switch self {
            case .restingHR: raw = day.restingHR
            case .hrv: raw = day.hrv.flatMap { $0 > 0 ? log($0) : nil }
            case .respiratoryRate: raw = day.respiratoryRate
            case .skinTemperature: raw = day.skinTemperature
            }
            guard let raw, raw.isFinite else { return nil }
            return raw
        }
    }

    enum Level: Int, Comparable, Sendable {
        case normal, slight, clear
        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

        var title: String {
            switch self {
            case .normal: "Unauffällig"
            case .slight: "Leicht abweichend"
            case .clear: "Deutlich abweichend"
            }
        }
    }

    enum Confidence: Int, Comparable, Sendable {
        case low, medium, high
        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
        var title: String {
            switch self {
            case .low: "Niedrig"
            case .medium: "Mittel"
            case .high: "Hoch"
            }
        }
    }

    /// Bekannte harmlose Gründe, die einen deutlichen Hinweis auf „leicht“ herabsetzen und im Text genannt werden.
    enum Confounder: String, CaseIterable, Sendable {
        case alcohol, lateTraining, travel, heat, shortSleep, medication

        var title: String {
            switch self {
            case .alcohol: "Alkohol"
            case .lateTraining: "spätes Training"
            case .travel: "Reise oder Zeitumstellung"
            case .heat: "Hitze"
            case .shortSleep: "wenig Schlaf"
            case .medication: "Medikamente"
            }
        }
    }

    struct Reading: Equatable, Sendable {
        let metric: Metric
        /// Heutiger Wert (HRV als ln) und Normalbereich.
        let value: Double
        let median: Double
        let sigma: Double
        /// Abweichung in robusten Standardabweichungen, positiv = Warnrichtung, auf −5…5 begrenzt.
        let z: Double
        let baselineNights: Int
        var isHigh: Bool { z >= IllnessAssessment.highThreshold }
    }

    static let baselineDays = 28
    static let skipRecentNights = 2
    static let minimumBaselineNights = 14
    static let minimumMetrics = 2
    static let highThreshold = 2.0
    static let slightIndex = 1.5
    static let clearIndex = 2.5
    static let cusumK = 0.5
    static let cusumH = 4.0
    static let cusumDays = 14

    let readings: [Reading]
    /// Mittel der Abweichungen aller verfügbaren Messwerte.
    let index: Double
    let highCount: Int
    let level: Level
    let confidence: Confidence
    let confounders: [Confounder]
    let cusumAlarm: Bool

    var highReadings: [Reading] { readings.filter(\.isHigh) }

    static let explanation = """
    Dein Normalbereich ist der Median deiner letzten 28 Tage (ohne die letzten zwei Nächte), die Streuung der MAD. \
    Verglichen werden Ruhepuls, HRV, Atemfrequenz und Hauttemperatur im Schlaf. Ein Hinweis erscheint, wenn mehrere Werte \
    in die gleiche Richtung abweichen oder die Abweichungen sich über Tage aufsummieren. \
    Die Schwellen sind nicht an Daten geprüft. Viele Hinweise sind Fehlalarme (Alkohol, Stress, spätes Training, wenig Schlaf). \
    Studien (Mishra 2020, Quer 2021) fanden Auffälligkeiten bei Infekten, aber mit mäßiger Treffsicherheit. \
    Wellness-Hinweis, keine Diagnose; bei Beschwerden frag einen Arzt.
    """

    // MARK: Statistik

    static func median(_ values: [Double]) -> Double? {
        let sorted = values.filter(\.isFinite).sorted()
        guard !sorted.isEmpty else { return nil }
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }

    /// Normalbereich eines Messwerts: Median und robuste Streuung (1,4826 × MAD, mindestens `floorSigma`).
    static func baseline(_ metric: Metric, history: [DayMetrics], before day: DayMetrics,
                         calendar: Calendar = .forma) -> (median: Double, sigma: Double, nights: Int)? {
        let end = calendar.startOfDay(for: day.date).adding(days: -skipRecentNights)   // exklusiv: die 2 Nächte davor bleiben draußen
        let start = calendar.startOfDay(for: day.date).adding(days: -(baselineDays + skipRecentNights))
        let values = history.filter { $0.date >= start && $0.date < end }.compactMap { metric.value(in: $0) }
        guard values.count >= minimumBaselineNights, let med = median(values),
              let mad = median(values.map { abs($0 - med) }) else { return nil }
        return (med, max(1.4826 * mad, metric.floorSigma), values.count)
    }

    /// Abweichungen und Tagesindex für einen Tag; `nil`, wenn weniger als zwei Messwerte einen Normalbereich haben.
    static func readings(day: DayMetrics, history: [DayMetrics], calendar: Calendar = .forma) -> [Reading]? {
        let result = Metric.allCases.compactMap { metric -> Reading? in
            guard let value = metric.value(in: day),
                  let base = baseline(metric, history: history, before: day, calendar: calendar) else { return nil }
            let z = min(5, max(-5, metric.direction * (value - base.median) / base.sigma))
            return Reading(metric: metric, value: value, median: base.median, sigma: base.sigma, z: z, baselineNights: base.nights)
        }
        return result.count >= minimumMetrics ? result : nil
    }

    static func index(of readings: [Reading]) -> Double {
        readings.isEmpty ? 0 : readings.reduce(0) { $0 + $1.z } / Double(readings.count)
    }

    static func isSlight(_ readings: [Reading]) -> Bool {
        readings.filter(\.isHigh).count >= 2 || index(of: readings) >= slightIndex
    }

    // MARK: Auswertung

    static func evaluate(day: DayMetrics, history: [DayMetrics], confounders known: Set<Confounder> = [],
                         calendar: Calendar = .forma) -> IllnessAssessment? {
        guard let today = readings(day: day, history: history, calendar: calendar) else { return nil }
        let prior = history.filter { $0.date < day.date }
        let dayIndex = index(of: today)
        let high = today.filter(\.isHigh).count

        // CUSUM über die letzten Tage bis heute.
        var cusum = 0.0
        var alarm = false
        let first = calendar.startOfDay(for: day.date).adding(days: -(cusumDays - 1))
        let days = (prior + [day]).filter { $0.date >= first }.sorted { $0.date < $1.date }
        var calm = 0
        for entry in days {
            let past = prior.filter { $0.date < entry.date }
            guard let r = readings(day: entry, history: past, calendar: calendar) else { continue }
            let s = index(of: r)
            cusum = max(0, cusum + s - cusumK)
            calm = s < slightIndex ? calm + 1 : 0
            if calm >= 3 { cusum = 0 }   // nach drei normalen Nächten zurücksetzen
            alarm = cusum > cusumH
        }

        let yesterday = prior.first { calendar.isDate($0.date, inSameDayAs: calendar.startOfDay(for: day.date).adding(days: -1)) }
        let yesterdaySlight = yesterday.flatMap { y in
            readings(day: y, history: prior.filter { $0.date < y.date }, calendar: calendar).map(isSlight)
        } ?? false
        let clear = (high >= 2 && yesterdaySlight) || dayIndex >= clearIndex || alarm
        let slight = isSlight(today)
        var level: Level = clear ? .clear : (slight ? .slight : .normal)

        var causes = known
        if let slept = day.sleep?.asleep, slept > 0, slept < 5 * 3600 { causes.insert(.shortSleep) }
        let listed = Confounder.allCases.filter(causes.contains)
        if level == .clear, !listed.isEmpty { level = .slight }   // wahrscheinlicher harmloser Grund statt Stufe 2

        let nights = today.map(\.baselineNights).min() ?? 0
        let confidence: Confidence = today.count >= 3 && nights >= 21 ? .high : (today.count >= 3 || nights >= 21 ? .medium : .low)
        return IllnessAssessment(readings: today, index: dayIndex, highCount: high, level: level, confidence: confidence,
                                 confounders: level == .normal ? [] : listed, cusumAlarm: alarm)
    }
}
