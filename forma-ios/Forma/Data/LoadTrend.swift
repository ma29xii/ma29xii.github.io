import Foundation

/// Belastungstrend (F17): Last der letzten 7 Tage im Verhältnis zu den letzten 4 Wochen (EWMA-ACWR nach Williams et al. 2017,
/// Br J Sports Med 51:209–210, PMID 27650255). KEINE Verletzungsprognose: Das Konzept ist umstritten (Impellizzeri et al. 2020,
/// Int J Sports Physiol Perform 15:907–913, PMID 32502973; Lolli et al. 2019, PMID 29101104) und die Zonen stammen aus dem
/// Teamsport (Gabbett 2016, Br J Sports Med 50:273–280, PMID 26758673). Heuristik, siehe reviews/konzept/07-studien.md, E.
enum LoadTrend {
    enum Zone: Sendable {
        case low, inRange, raised, high

        init(ratio: Double) {
            switch ratio {
            case ..<0.8: self = .low
            case ..<1.3: self = .inRange
            case ...1.5: self = .raised
            default: self = .high
            }
        }

        var title: String {
            switch self {
            case .low: "Niedrig"
            case .inRange: "Im Rahmen"
            case .raised: "Erhöht"
            case .high: "Stark erhöht"
            }
        }
    }

    struct Result: Equatable, Sendable {
        let acute: Double
        let chronic: Double
        let ratio: Double
        var zone: Zone { Zone(ratio: ratio) }
    }

    static let acuteDays = 7.0
    static let chronicDays = 28.0
    static let minimumHistoryDays = 28
    /// Unter diesem Anteil am Median der eigenen Tageslast ist die chronische Last zu klein für einen stabilen Quotienten.
    static let chronicFloor = 0.2

    /// Tageslast: aktive Energie plus 4 kcal je Trainingsminute (dieselbe Einheit wie die Belastung im Score, nicht mit anderen gemischt).
    static func dailyLoad(_ day: DayMetrics) -> Double {
        let kcal = day.activeEnergy.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0
        let minutes = WorkoutSummary.totalDuration(day.workouts) / 60
        return kcal + (minutes.isFinite && minutes > 0 ? minutes * 4 : 0)
    }

    /// Ruhetage zählen als Last 0, damit sie die Last senken. `nil` bei weniger als 28 Tagen Verlauf oder zu kleiner chronischer Last.
    static func evaluate(days: [DayMetrics], endingAt end: Date, calendar: Calendar = .forma) -> Result? {
        let last = calendar.startOfDay(for: end)
        let relevant = days.filter { $0.date <= end.addingTimeInterval(86_400) && calendar.startOfDay(for: $0.date) <= last }
        guard let first = relevant.map({ calendar.startOfDay(for: $0.date) }).min(),
              let span = calendar.dateComponents([.day], from: first, to: last).day,
              span + 1 >= minimumHistoryDays else { return nil }
        var byDay: [Date: Double] = [:]
        for day in relevant { byDay[calendar.startOfDay(for: day.date), default: 0] += dailyLoad(day) }
        let loads = (0...span).map { byDay[first.adding(days: $0)] ?? 0 }
        let seed = loads.prefix(7).reduce(0, +) / Double(min(7, loads.count))
        let lambdaA = 2 / (acuteDays + 1), lambdaC = 2 / (chronicDays + 1)
        var acute = seed, chronic = seed
        for load in loads.dropFirst(7) {
            acute = lambdaA * load + (1 - lambdaA) * acute
            chronic = lambdaC * load + (1 - lambdaC) * chronic
        }
        let recent = Array(loads.suffix(90)).sorted()
        let median = recent[recent.count / 2]
        guard chronic > 0, chronic >= chronicFloor * median else { return nil }
        return Result(acute: acute, chronic: chronic, ratio: acute / chronic)
    }

    static let explanation = """
    Belastungstrend: Deine Last der letzten 7 Tage im Verhältnis zu deinen letzten 4 Wochen (gleitender Durchschnitt). \
    Zwischen 0,8 und 1,3 gilt als im Rahmen, darüber als erhöht. Die Zonen stammen aus dem Teamsport und sind für dich nur ein Richtwert. \
    Das ist keine Verletzungsprognose; die Studienlage dazu ist umstritten. Wellness-Hinweis, keine Diagnose.
    """
}
