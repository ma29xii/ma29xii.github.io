import Foundation

/// Lokale Berechnung der drei Ringe (0–100).
enum ScoreEngine {
    struct Baseline: Sendable {
        var mean: Double
        var sd: Double
        func z(_ value: Double) -> Double { sd > 0.0001 ? (value - mean) / sd : 0 }
    }

    static func baseline(_ raw: [Double], minimumRelativeSpread: Double = 0.04) -> Baseline? {
        let values = raw.filter(\.isFinite)
        guard values.count >= 4 else { return nil }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return Baseline(mean: mean, sd: max(sqrt(variance), mean * minimumRelativeSpread))
    }

    static func baseline(for value: KeyPath<DayMetrics, Double?>, today: DayMetrics,
                         history: [DayMetrics]) -> Baseline? {
        let series: MetricSeries
        switch value {
        case \DayMetrics.hrv: series = .hrv
        case \DayMetrics.restingHR: series = .restingHR
        case \DayMetrics.respiratoryRate: series = .respiratoryRate
        default: return baseline(history.compactMap { $0[keyPath: value] })
        }
        return baseline(history.compactMap { previous in
            sameBaselineSource(for: series, today: today, previous: previous) ? previous[keyPath: value] : nil
        })
    }

    static func sameBaselineSource(for series: MetricSeries, today: DayMetrics, previous: DayMetrics) -> Bool {
        guard let origin = today.origins?[series]?.first else { return previous.origins?[series] == nil }
        return origin.device != nil && previous.origins?[series] == [origin]
    }

    /// Schlafwert: Dauer gegen Bedarf (60 %), Effizienz (20 %), Tief- und REM-Anteil (20 %).
    static func sleepScore(_ night: SleepNight?, need: TimeInterval) -> Int {
        guard let night, let breakdown = SleepScoreBreakdown.make(night, need: need) else { return 0 }
        return breakdown.total
    }

    /// Erholung: HRV und Ruhepuls gegen deinen 30-Tage-Normalwert, dazu Schlaf und Atemfrequenz.
    static func recovery(today: DayMetrics, history: [DayMetrics], sleepScore: Int) -> Int {
        var score = 58.0
        if let hrv = today.hrv, let b = baseline(for: \.hrv, today: today, history: history) { score += 10 * clampZ(b.z(hrv)) }
        if let rhr = today.restingHR, let b = baseline(for: \.restingHR, today: today, history: history) { score -= 7 * clampZ(b.z(rhr)) }
        if let resp = today.respiratoryRate, let b = baseline(for: \.respiratoryRate, today: today, history: history) { score -= 4 * clampZ(b.z(resp)) }
        if sleepScore > 0 { score += 0.25 * Double(sleepScore - 70) }
        return Int(score.rounded()).clamped(1, 99)
    }

    /// Belastung: aktive Energie und Trainingszeit, gesättigt gegen 100.
    static func strain(_ day: DayMetrics) -> Int {
        let kcal = day.activeEnergy ?? 0
        let workoutMinutes = WorkoutSummary.totalDuration(day.workouts) / 60
        let load = kcal + workoutMinutes * 4
        return Int((100 * (1 - exp(-load / 1100))).rounded()).clamped(0, 100)
    }

    /// Empfohlener Belastungsbereich aus der Erholung.
    static func target(recovery: Int) -> ClosedRange<Int> {
        if recovery >= 67 { return 35...55 }
        if recovery >= 34 { return 25...40 }
        return 10...25
    }

    /// Schlafbedarf: Grundbedarf + Belastung von heute + Abbau der Schuld.
    static func sleepNeed(strain: Int, debt: TimeInterval, base: TimeInterval = 7.75 * 3600,
                          nap: TimeInterval = 0) -> TimeInterval {
        base + Double(strain) * 18 + debtExtra(debt) - napCredit(nap, limit: napNeedReductionLimit)
    }

    /// Nickerchen: Sie senken den Bedarf der Nacht und mindern die Schuld, aber nur zur Hälfte und gedeckelt, weil Tagschlaf
    /// weniger erholsam ist als Nachtschlaf und den Nachtschlaf verkürzen kann. Quellen: Faraut et al. 2011, Sleep Med Rev
    /// 15(4):259–267 (Nickerchen mildern Müdigkeit und Leistungseinbußen nach Schlafmangel); Milner & Cote 2009,
    /// J Sleep Res 18(2):272–281 (Nutzen je nach Dauer; lange Nickerchen sind weniger sinnvoll).
    static let napCreditRate = 0.5
    static let napCreditCap: TimeInterval = 90 * 60
    static let napNeedReductionLimit: TimeInterval = 45 * 60

    static func napCredit(_ nap: TimeInterval, limit: TimeInterval = napCreditCap) -> TimeInterval {
        guard nap.isFinite, nap > 0 else { return 0 }
        return min(min(nap, napCreditCap) * napCreditRate, limit)
    }

    /// Schlafschuld: Fehlzeit gegenüber dem Bedarf, fortlaufend über die letzten 7 Kalendertage gerechnet.
    /// Jede kurze Nacht erhöht die Schuld; jede lange Nacht baut sie nur zur Hälfte ab, weil Erholungsschlaf Verluste
    /// nicht eins zu eins ausgleicht. Gedeckelt bei 8 h. Fehlende Nächte zählen weder als 0 noch als Ausgleich.
    /// Quellen: Van Dongen et al. 2003, Sleep 26(2):117–126 (Defizite summieren sich über Nächte);
    /// Banks & Dinges 2007, J Clin Sleep Med 3(5):519–528 und Kitamura et al. 2016, Sci Rep 6:35812
    /// (Erholung nach Schlafmangel braucht mehrere Nächte und ist unvollständig).
    /// `history` muss die letzte Nacht enthalten (bei `DashboardDay` also `history + [day]`, siehe `DashboardDay.sleepDebt`).
    static let sleepDebtWindowDays = 7
    static let sleepDebtMinimumNights = 4
    static let sleepDebtRepayRate = 0.5
    static let sleepDebtCap: TimeInterval = 8 * 3600

    static func sleepDebt(history: [DayMetrics], base: TimeInterval = 7.75 * 3600) -> TimeInterval {
        let nights = sleepNightsInWindow(history)
        guard nights.count >= sleepDebtMinimumNights, base.isFinite, base > 0 else { return 0 }
        var debt: TimeInterval = 0
        for slept in nights {
            if slept < base { debt += base - slept } else { debt = max(0, debt - (slept - base) * sleepDebtRepayRate) }
        }
        return min(sleepDebtCap, debt)
    }

    /// Schlafzeiten (Sekunden, älteste zuerst) der Nächte mit Messung in den letzten 7 Kalendertagen bis zur letzten bekannten Nacht.
    static func sleepNightsInWindow(_ history: [DayMetrics]) -> [TimeInterval] {
        guard let last = history.map(\.date).max() else { return [] }
        let first = last.startOfDay.adding(days: -(sleepDebtWindowDays - 1))
        return history.filter { $0.date.startOfDay >= first }
            .sorted { $0.date < $1.date }
            .compactMap { day -> TimeInterval? in
                let slept = day.sleep?.asleep ?? 0
                guard slept.isFinite, slept > 0 else { return nil }
                return slept + napCredit(day.napSeconds ?? 0)
            }
    }

    /// Aufschlag auf den Bedarf der nächsten Nacht: ein Viertel der Schuld (bis 2 h gerechnet), also höchstens 30 Minuten.
    static func debtExtra(_ debt: TimeInterval) -> TimeInterval { min(max(0, debt), 2 * 3600) * 0.25 }

    /// Bedarf der vergangenen Nacht anhand der Daten vor dem Aufwachen.
    static func sleepNeedForLastNight(history: [DayMetrics]) -> TimeInterval {
        sleepNeed(strain: history.last.map { strain($0) } ?? 0,
                  debt: sleepDebt(history: Array(history.dropLast())))
    }

    static func hasSleepHistory(_ history: [DayMetrics]) -> Bool {
        sleepNightsInWindow(history).count >= sleepDebtMinimumNights
    }

    static func measuredNeedForLastNight(on day: Date, history: [DayMetrics]) -> TimeInterval? {
        let prior = history.filter { $0.date < day }.sorted { $0.date < $1.date }
        guard let yesterday = prior.last, yesterday.date.startOfDay == day.startOfDay.adding(days: -1),
              yesterday.activeEnergy != nil || !yesterday.workouts.isEmpty else { return nil }
        let firstNight = yesterday.date.startOfDay.adding(days: -7)
        let basis = prior.filter { $0.date >= firstNight }
        guard hasSleepHistory(Array(basis.dropLast())) else { return nil }
        return sleepNeedForLastNight(history: basis)
    }

    static func scores(today: DayMetrics, history: [DayMetrics], now: Date = .now) -> DayScores {
        // Die Nacht vor heute gehört zur Schuld (und damit zum Bedarf der kommenden Nacht).
        let debt = sleepDebt(history: history.filter { $0.date < today.date } + [today])
        let strainValue = strain(today)
        let need = sleepNeed(strain: strainValue, debt: debt, nap: today.napSeconds ?? 0)
        // Die vergangene Nacht wird am Bedarf von *gestern* gemessen – sonst ändert sich ihr Wert,
        // nur weil du heute trainierst (Codex R-02-09/A-13).
        let sleepValue = measuredNeedForLastNight(on: today.date, history: history)
            .map { sleepScore(today.sleep, need: $0) } ?? 0
        let rec = recovery(today: today, history: history, sleepScore: sleepValue)
        let hour = Double(Calendar.forma.component(.hour, from: now))
        let dayFatigue = max(0, hour - 8) * 1.4
        var stress = 1.2 + Double(strainValue) / 120
        if let rhr = today.restingHR, let b = baseline(for: \.restingHR, today: today, history: history) { stress += 0.3 * clampZ(b.z(rhr)) }
        if let hrv = today.hrv, let b = baseline(for: \.hrv, today: today, history: history) { stress -= 0.2 * clampZ(b.z(hrv)) }
        let stressValue = min(3, max(0, stress))
        // Wie Bevels Energy Bank: Morgenladung aus Recovery und Schlaf, Belastung, Tageszeit und erhöhter Stress zehren.
        let stressDrain = max(0, stressValue - 1.2) * 6
        let energy = Int((Double(rec) * 0.65 + Double(sleepValue) * 0.35 - Double(strainValue) * 0.3 - dayFatigue - stressDrain)
            .rounded()).clamped(3, 100)
        return DayScores(recovery: rec, sleep: sleepValue, strain: strainValue, target: target(recovery: rec),
                         energy: energy, stress: stressValue, sleepNeed: need, sleepDebt: debt)
    }

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func clampZ(_ z: Double) -> Double { min(2, max(-2, z)) }
}

extension Int {
    func clamped(_ lo: Int, _ hi: Int) -> Int { Swift.min(hi, Swift.max(lo, self)) }
}

/// Geschätztes Maximalgewicht (Epley).
enum OneRepMax {
    static func epley(weight: Double, reps: Int) -> Double {
        guard reps > 0, weight > 0 else { return 0 }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }
}
