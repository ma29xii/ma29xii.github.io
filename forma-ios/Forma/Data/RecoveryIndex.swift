import Foundation

/// „Erholung“ als Mehrwochen-Wert (F18). Bewusst NICHT „Resilienz“: Wearable-HRV misst keine Psyche und Resilienz-Scores einzelner Hersteller
/// sind nicht öffentlich validiert (reviews/konzept/07-studien.md, G). Wellness-Kennzahl, keine Diagnose.
/// Nächtlicher Index = 50 + 15 × (0,5·zHRV − 0,35·zRuhepuls − 0,15·zAtmung), z robust (Median/MAD, Leys et al. 2013, J Exp Soc Psychol 49:764–766)
/// gegen die 60 Tage davor. Die Gewichte sind HEURISTIK. HRV-Hintergrund: Shaffer & Ginsberg 2017, Front Public Health 5:258 (PMID 29034226);
/// Kim et al. 2018, Psychiatry Investig 15:235–245 (PMID 29486547).
enum RecoveryIndex {
    struct Summary: Equatable, Sendable {
        /// Median der Nächte der letzten 28 Tage (50 = dein Normal).
        let current: Double
        /// Median der 28 Tage davor, falls genug Nächte vorliegen.
        let previous: Double?
        let nights: Int
        /// Typische Tage bis zur Rückkehr zum Normal nach einer schwachen Nacht; `nil` bei weniger als 3 Ereignissen in 90 Tagen.
        let returnDays: Double?
        var change: Double? { previous.map { current - $0 } }
    }

    static let baselineDays = 60
    static let minimumBaselineNights = 14
    static let windowDays = 28
    static let minimumNights = 14
    static let eventBelow = 35.0
    static let returnAtLeast = 45.0
    static let minimumEvents = 3
    private static let weights: [(IllnessAssessment.Metric, Double)] = [(.hrv, 0.5), (.restingHR, 0.35), (.respiratoryRate, 0.15)]

    /// Index einer Nacht; `nil` ohne HRV und Ruhepuls oder bei zu kurzem Normalbereich.
    static func nightly(day: DayMetrics, history: [DayMetrics], calendar: Calendar = .forma) -> Double? {
        let start = calendar.startOfDay(for: day.date)
        let from = start.adding(days: -baselineDays)
        let past = history.filter { $0.date >= from && $0.date < start }
        var weighted = 0.0, total = 0.0
        var hasCore = false
        for (metric, weight) in weights {
            guard let value = metric.value(in: day) else { continue }
            let values = past.compactMap { metric.value(in: $0) }
            guard values.count >= minimumBaselineNights, let med = IllnessAssessment.median(values),
                  let mad = IllnessAssessment.median(values.map { abs($0 - med) }) else { continue }
            let sigma = max(1.4826 * mad, metric.floorSigma)
            let z = min(5, max(-5, (value - med) / sigma))
            // Höher ist besser nur bei der HRV; bei Ruhepuls und Atmung zählt ein niedrigerer Wert als besser.
            weighted += weight * (metric == .hrv ? z : -z)
            total += weight
            if metric == .hrv || metric == .restingHR { hasCore = true }
        }
        guard hasCore, total > 0 else { return nil }
        return min(100, max(0, 50 + 15 * weighted / total))
    }

    static func summary(days: [DayMetrics], endingAt end: Date, calendar: Calendar = .forma) -> Summary? {
        let last = calendar.startOfDay(for: end)
        let relevant = days.filter { $0.date <= end }.sorted { $0.date < $1.date }
        var series: [(date: Date, value: Double)] = []
        for (index, day) in relevant.enumerated() where calendar.startOfDay(for: day.date) >= last.adding(days: -90) {
            if let value = nightly(day: day, history: Array(relevant[..<index]), calendar: calendar) {
                series.append((calendar.startOfDay(for: day.date), value))
            }
        }
        let recent = series.filter { $0.date > last.adding(days: -windowDays) }.map(\.value)
        guard recent.count >= minimumNights, let current = IllnessAssessment.median(recent) else { return nil }
        let earlier = series.filter { $0.date <= last.adding(days: -windowDays) && $0.date > last.adding(days: -2 * windowDays) }.map(\.value)
        return Summary(current: current, previous: earlier.count >= minimumNights ? IllnessAssessment.median(earlier) : nil,
                       nights: recent.count, returnDays: returnDays(series, calendar: calendar))
    }

    /// Tage von einer schwachen Nacht (< 35) bis zur ersten Nacht ≥ 45; Median, mindestens 3 abgeschlossene Ereignisse.
    static func returnDays(_ series: [(date: Date, value: Double)], calendar: Calendar = .forma) -> Double? {
        var durations: [Double] = []
        var eventStart: Date?
        for entry in series {
            if let start = eventStart {
                if entry.value >= returnAtLeast {
                    let days = calendar.dateComponents([.day], from: start, to: entry.date).day ?? 0
                    durations.append(Double(days))
                    eventStart = nil
                }
            } else if entry.value < eventBelow {
                eventStart = entry.date
            }
        }
        return durations.count >= minimumEvents ? IllnessAssessment.median(durations) : nil
    }

    static let explanation = """
    „Erholung“ zeigt, wie nah deine Nächte an deinem eigenen Normal liegen (50 = dein Normal). Sie fasst HRV, Ruhepuls und Atemfrequenz im Schlaf \
    gegen deine letzten 60 Tage zusammen; der große Wert ist der Median von 4 Wochen. Die Gewichte sind eine Schätzung. \
    Die HRV hängt auch von Schlaf, Alkohol, Training, Atmung und deinem Gerät ab. Das ist keine Messung deiner Psyche und kein Gesundheitsurteil; \
    bei dauerhaft niedrigen Werten und Beschwerden frag eine Ärztin oder einen Arzt.
    """
}
