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
    /// Nickerchen des Tages zählen als Gutschrift im Dauer-Anteil (`napCredit`), nie für Effizienz oder Phasen.
    static func sleepScore(_ night: SleepNight?, need: TimeInterval, napCredit: TimeInterval = 0) -> Int {
        guard let night, let breakdown = SleepScoreBreakdown.make(night, need: need, napCredit: napCredit) else { return 0 }
        return breakdown.total
    }

    /// Erholung: HRV und Ruhepuls gegen deinen 30-Tage-Normalwert, dazu Schlaf und Atemfrequenz.
    static func recovery(today: DayMetrics, history: [DayMetrics], sleepScore: Int) -> Int {
        var score = 58.0
        if let hrv = today.hrv, let b = baseline(for: \.hrv, today: today, history: history) { score += 10 * clampZ(b.z(hrv)) }
        if let rhr = today.restingHR, let b = baseline(for: \.restingHR, today: today, history: history) { score -= 7 * clampZ(b.z(rhr)) }
        if let resp = today.respiratoryRate, let b = baseline(for: \.respiratoryRate, today: today, history: history) { score -= 4 * clampZ(b.z(resp)) }
        if sleepScore > 0 { score += 0.25 * Double(sleepScore - 70) }
        return Int(finite: score).clamped(1, 99)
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

    /// Schlafbedarf: Grundbedarf + Belastung von heute + Abbau der Schuld. Nickerchen senken den Grundbedarf nicht
    /// (07-studien.md, K: Ein Nickerchen ersetzt keine Nacht), sie mindern die Schuld und damit den Zuschlag (`debtExtra`),
    /// und sie zählen als Gutschrift im Dauer-Anteil des Schlafwerts.
    static func sleepNeed(strain: Int, debt: TimeInterval, base: TimeInterval = sleepDebtBase()) -> TimeInterval {
        base + Double(strain) * 18 + debtExtra(debt)
    }

    /// Nickerchen: nur ab 10 Minuten, zur Hälfte, höchstens 90 Minuten gerechnet (also 45 Minuten Gutschrift pro Tag).
    /// HEURISTIK, nicht quantifiziert. Quellen: Milner & Cote 2009, J Sleep Res 18(2):272–281 (PMID 19645971);
    /// Brooks & Lack 2006, Sleep 29(6):831–840 (PMID 16796222): Kurze Nickerchen helfen gegen Müdigkeit.
    static let napCreditRate = 0.5
    static let napCreditCap: TimeInterval = 90 * 60
    static let napMinimum: TimeInterval = 10 * 60

    static func napCredit(_ nap: TimeInterval) -> TimeInterval {
        guard nap.isFinite, nap >= napMinimum else { return 0 }
        return min(nap, napCreditCap) * napCreditRate
    }

    /// Geschätzte Schlafschuld (HEURISTIK, keine validierte Formel). Über die letzten 14 Nächte:
    /// Defizit gegenüber dem Bedarf zählt voll, Überschuss nur halb (Erholungsschlaf gleicht nicht eins zu eins aus),
    /// neuere Nächte zählen mehr (Halbwertszeit 7 Tage). Deckel 10 h. Fehlende Nächte werden übersprungen, unter 10 gemessenen
    /// Nächten gibt es keinen Wert. Quellen für die Richtung: Van Dongen et al. 2003, Sleep 26(2):117–126 (PMID 12683469);
    /// Belenky et al. 2003, J Sleep Res 12(1):1–12 (PMID 12603781); Kitamura et al. 2016, Sci Rep 6:35812 (PMID 27775095):
    /// Defizite summieren sich, Erholung braucht mehrere Nächte. Siehe reviews/konzept/07-studien.md, B.
    /// `history` muss die letzte Nacht enthalten (bei `DashboardDay`: `history + [day]`, siehe `DashboardDay.sleepDebt`).
    static let sleepDebtWindowDays = 14
    static let sleepDebtHalfLifeDays = 7.0
    static let sleepDebtSurplusWeight = 0.5
    /// Ab 5 gemessenen Nächten gibt es einen Wert; bis 9 Nächte gilt er als grobe Schätzung (`sleepDebtIsRough`).
    static let sleepDebtMinimumNights = 5
    static let sleepDebtReliableNights = 10
    static let sleepDebtCap: TimeInterval = 10 * 3600

    /// Bedarf für die Schuld: Mitte des Altersbereichs (`SleepRequirement`, NSF/AASM), wenn das Geburtsjahr bekannt ist,
    /// sonst die bisherigen 7,75 h. Geburtsjahr wie in `DataHub.person` aus `forma.birthYear`.
    static func sleepDebtBase(defaults: UserDefaults = .standard, now: Date = .now) -> TimeInterval {
        let year = defaults.integer(forKey: "forma.birthYear")
        let current = Calendar.forma.component(.year, from: now)
        guard (1900...current).contains(year) else { return 7.75 * 3600 }
        return SleepRequirement.baseNeed(age: Double(current - year))
    }

    static func sleepDebtIsRough(_ history: [DayMetrics]) -> Bool {
        sleepNights(history, days: sleepDebtWindowDays).count < sleepDebtReliableNights
    }

    static func sleepDebt(history: [DayMetrics], base: TimeInterval = sleepDebtBase(),
                          minimumNights: Int = sleepDebtMinimumNights) -> TimeInterval {
        let nights = sleepNights(history, days: sleepDebtWindowDays)
        guard nights.count >= minimumNights, base.isFinite, base > 0 else { return 0 }
        var sum = 0.0
        for night in nights {
            let diff = base - night.slept
            let signed = diff > 0 ? diff : diff * sleepDebtSurplusWeight
            sum += pow(0.5, Double(night.age) / sleepDebtHalfLifeDays) * signed
        }
        return min(sleepDebtCap, max(0, sum))
    }

    /// Nächte mit Messung in den letzten `days` Kalendertagen bis zur letzten bekannten Nacht (`age` 0 = letzte Nacht);
    /// Schlafzeit inklusive Nickerchen-Gutschrift des Tages.
    static func sleepNights(_ history: [DayMetrics], days: Int) -> [(age: Int, slept: TimeInterval)] {
        guard let last = history.map(\.date).max()?.startOfDay else { return [] }
        let first = last.adding(days: -(days - 1))
        return history.filter { $0.date.startOfDay >= first }
            .compactMap { day -> (age: Int, slept: TimeInterval)? in
                let slept = day.sleep?.asleep ?? 0
                guard slept.isFinite, slept > 0 else { return nil }
                let age = Calendar.forma.dateComponents([.day], from: day.date.startOfDay, to: last).day ?? 0
                return (age, slept + napCredit(day.napSeconds ?? 0))
            }
    }

    /// Aufschlag auf die nächste Nacht: ein Viertel der Schuld, höchstens 1 Stunde (nie „alles in einer Nacht“ abbauen;
    /// 07-studien.md, B: `min(1 h, Schuld / 4)`).
    static func debtExtra(_ debt: TimeInterval) -> TimeInterval { min(3600, max(0, debt) / 4) }

    /// Bedarf der vergangenen Nacht anhand der Daten vor dem Aufwachen.
    static func sleepNeedForLastNight(history: [DayMetrics]) -> TimeInterval {
        sleepNeed(strain: history.last.map { strain($0) } ?? 0,
                  debt: sleepDebt(history: Array(history.dropLast()), minimumNights: 4))
    }

    /// Mindestens vier gemessene Nächte in den letzten 7 Tagen.
    static func hasSleepHistory(_ history: [DayMetrics]) -> Bool {
        sleepNights(history, days: 7).count >= 4
    }

    /// Genug Nächte für eine Schlafschuld-Schätzung (5 von 14).
    static func hasSleepDebtBasis(_ history: [DayMetrics]) -> Bool {
        sleepNights(history, days: sleepDebtWindowDays).count >= sleepDebtMinimumNights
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
        let need = sleepNeed(strain: strainValue, debt: debt)
        // Die vergangene Nacht wird am Bedarf von *gestern* gemessen – sonst ändert sich ihr Wert,
        // nur weil du heute trainierst (Codex R-02-09/A-13).
        let sleepValue = measuredNeedForLastNight(on: today.date, history: history)
            .map { sleepScore(today.sleep, need: $0, napCredit: napCredit(today.napSeconds ?? 0)) } ?? 0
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
