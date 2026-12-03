import Foundation

/// Tagesansicht und Vergleich verwenden ausschließlich Daten bis zum gewählten Tag.
struct DashboardDay: Sendable {
    let day: DayMetrics
    let history: [DayMetrics]
    let sleepScore: Int?
    let recovery: Int?
    let strain: Int?

    /// `frozen`: die beim Abschluss des Tages gespeicherten Scores. Sie gehen vor, damit die Rückschau stabil bleibt.
    init(day: DayMetrics, history: [DayMetrics], frozen: DaySnapshot? = nil) {
        self.day = day
        let previous = day.date.adding(days: -30)
        let prior = history.filter { $0.date >= previous && $0.date < day.date }
        self.history = prior
        let sleepScore = frozen?.sleepScore ?? Self.sleepScore(day, history: prior)
        self.sleepScore = sleepScore
        let hasHeartBasis = (day.hrv != nil && ScoreEngine.baseline(for: \.hrv, today: day, history: prior) != nil)
            || (day.restingHR != nil && ScoreEngine.baseline(for: \.restingHR, today: day, history: prior) != nil)
        recovery = frozen?.recovery ?? (hasHeartBasis ? ScoreEngine.recovery(today: day, history: prior, sleepScore: sleepScore ?? 0) : nil)
        strain = frozen?.strain ?? (day.activeEnergy != nil || !day.workouts.isEmpty ? ScoreEngine.strain(day) : nil)
    }

    /// Schlafschuld inklusive der Nacht von heute (`history` enthält nur frühere Tage).
    var sleepDebt: TimeInterval { ScoreEngine.sleepDebt(history: history + [day]) }

    func baseline(for value: KeyPath<DayMetrics, Double?>) -> ScoreEngine.Baseline? {
        ScoreEngine.baseline(for: value, today: day, history: history)
    }

    func baseline(_ value: (DayMetrics) -> Double?) -> ScoreEngine.Baseline? {
        ScoreEngine.baseline(history.compactMap { previous in
            var compatible = previous
            if !ScoreEngine.sameBaselineSource(for: .hrv, today: day, previous: previous) { compatible.hrv = nil }
            if !ScoreEngine.sameBaselineSource(for: .restingHR, today: day, previous: previous) { compatible.restingHR = nil }
            if !ScoreEngine.sameBaselineSource(for: .respiratoryRate, today: day, previous: previous) {
                compatible.respiratoryRate = nil
            }
            return value(compatible)
        })
    }

    /// Für historische Schlafwerte wird stets der Bedarf der jeweiligen Nacht zugrunde gelegt.
    static func sleepScore(_ day: DayMetrics, history: [DayMetrics]) -> Int? {
        guard let night = day.sleep, night.asleep > 0,
              let need = ScoreEngine.measuredNeedForLastNight(on: day.date, history: history) else { return nil }
        return ScoreEngine.sleepScore(night, need: need, napCredit: ScoreEngine.napCredit(day.napSeconds ?? 0))
    }

    var sleepNeed: TimeInterval? {
        guard (day.sleep?.asleep ?? 0) > 0 else { return nil }
        return ScoreEngine.measuredNeedForLastNight(on: day.date, history: history)
    }

    /// Anteil der letzten erfassten Schlafstarts, die höchstens eine Stunde vom aktuellen Start abweichen.
    var sleepRegularity: Double? {
        guard let night = day.sleep, night.asleep > 0 else { return nil }
        return Self.sleepRegularity(night, history: history)
    }

    static func sleepRegularity(_ night: SleepNight, history: [DayMetrics]) -> Double? {
        let starts = history.suffix(7).compactMap { day in
            day.sleep.flatMap { $0.asleep > 0 ? $0.start : nil }
        }
        guard starts.count >= 4 else { return nil }
        func minuteOfDay(_ date: Date) -> Int {
            let parts = Calendar.forma.dateComponents([.hour, .minute], from: date)
            return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        let minute = minuteOfDay(night.start)
        let similar = starts.filter {
            let difference = abs(minuteOfDay($0) - minute)
            return min(difference, 1440 - difference) <= 60
        }
        return Double(similar.count) / Double(starts.count)
    }

    static func restorativeFraction(_ night: SleepNight) -> Double? {
        guard night.hasCompleteStages, night.asleep > 0 else { return nil }
        let restorative = SleepNight.unionLength(night.segments.filter { $0.stage == .deep || $0.stage == .rem })
        return min(1, restorative / night.asleep)
    }

    static func workoutTime(_ day: DayMetrics, strengthOnly: Bool = false) -> Double? {
        let workouts = strengthOnly ? day.workouts.filter(\.isStrength) : day.workouts
        guard !workouts.isEmpty else { return nil }
        return WorkoutSummary.totalDuration(workouts)
    }
}

struct StressSlot: Identifiable, Sendable {
    let start: Date
    let end: Date
    let value: Double?
    var id: Date { start }
}

enum StressZone: Int, CaseIterable, Identifiable, Sendable {
    case low, medium, high
    var id: Int { rawValue }

    init(value: Double) {
        if value < 1 { self = .low }
        else if value < 2 { self = .medium }
        else { self = .high }
    }

    var title: String {
        switch self {
        case .low: "Niedrig"
        case .medium: "Mittel"
        case .high: "Hoch"
        }
    }

    func duration(in slots: [StressSlot]) -> TimeInterval {
        slots.reduce(0) { total, slot in
            guard let value = slot.value, value.isFinite, Self(value: value) == self else { return total }
            return total + max(0, slot.end.timeIntervalSince(slot.start))
        }
    }
}
