import XCTest
@testable import Forma

final class SleepDebtTests: XCTestCase {
    private let calendar = Calendar.forma
    private let need = 7.75 * 3600
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    private func night(_ daysAgo: Int, hours: Double?) -> DayMetrics {
        let date = today.adding(days: -daysAgo)
        guard let hours else { return DayMetrics(date: date) }
        return DayMetrics(date: date, sleep: SleepNight(start: date.addingTimeInterval(-hours * 3600 + 7 * 3600),
                                                        end: date.addingTimeInterval(7 * 3600),
                                                        segments: [], reportedAsleep: hours * 3600))
    }

    /// Gewichtssumme der letzten `count` Nächte (0 = letzte Nacht), Halbwertszeit 7 Tage.
    private func weight(_ count: Int) -> Double { (0..<count).reduce(0) { $0 + pow(0.5, Double($1) / 7) } }

    func testDeficitIsWeightedByRecencyAndNeedsFiveNights() {
        let ten = (0..<10).map { night(9 - $0, hours: 6.75) }   // je 1 h Defizit
        XCTAssertEqual(ScoreEngine.sleepDebt(history: ten, base: need), weight(10) * 3600, accuracy: 1)
        XCTAssertFalse(ScoreEngine.sleepDebtIsRough(ten))
        let five = Array(ten.suffix(5))
        XCTAssertEqual(ScoreEngine.sleepDebt(history: five, base: need), weight(5) * 3600, accuracy: 1)
        XCTAssertTrue(ScoreEngine.sleepDebtIsRough(five))
        XCTAssertEqual(ScoreEngine.sleepDebt(history: Array(ten.suffix(4)), base: need), 0)   // unter fünf Nächten kein Wert
    }

    func testBaseUsesAgeFromBirthYearElseOldDefault() throws {
        let name = "SleepDebtTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(ScoreEngine.sleepDebtBase(defaults: defaults), 7.75 * 3600)
        defaults.set(1990, forKey: "forma.birthYear")
        XCTAssertEqual(ScoreEngine.sleepDebtBase(defaults: defaults), SleepRequirement.baseNeed(age: Double(Calendar.forma.component(.year, from: .now) - 1990)))
    }

    func testSurplusCountsHalfAndNeverGoesBelowZero() {
        // Neun Nächte mit 1 h Defizit, die letzte mit 2 h Überschuss: Überschuss zählt halb (−1 h, Gewicht 1).
        let history = (1...9).map { night($0, hours: 6.75) } + [night(0, hours: 9.75)]
        let expected = (weight(10) - 1) * 3600 - 3600
        XCTAssertEqual(ScoreEngine.sleepDebt(history: history, base: need), expected, accuracy: 1)
        let rested = (0..<14).map { night(13 - $0, hours: 10) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: rested, base: need), 0)
    }

    func testDebtIsCapped() {
        let awful = (0..<14).map { night(13 - $0, hours: 4) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: awful, base: need), ScoreEngine.sleepDebtCap)
    }

    func testMissingNightsAreSkippedNotCountedAsZero() {
        let history = (0..<14).map { night(13 - $0, hours: $0 < 10 ? nil : 6.75) }   // 4 Nächte → zu wenig
        XCTAssertEqual(ScoreEngine.sleepDebt(history: history, base: need), 0)
        XCTAssertFalse(ScoreEngine.hasSleepDebtBasis(history))
        let enough = (0..<14).map { night(13 - $0, hours: $0 % 4 == 0 ? nil : 6.75) }   // 10 Nächte
        XCTAssertTrue(ScoreEngine.hasSleepDebtBasis(enough))
        XCTAssertGreaterThan(ScoreEngine.sleepDebt(history: enough, base: need), 0)
    }

    func testOnlyTheLastFourteenCalendarDaysCount() {
        let old = night(40, hours: 3)
        let recent = (0..<10).map { night(9 - $0, hours: 7.75) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: [old] + recent, base: need), 0)
    }

    func testDashboardDayIncludesLastNight() {
        let prior = (1...9).map { night($0, hours: 7.75) }
        let day = night(0, hours: 5.75)   // heute Morgen: 2 h Defizit, Gewicht 1
        let dashboard = DashboardDay(day: day, history: prior)
        XCTAssertEqual(dashboard.sleepDebt, 2 * 3600, accuracy: 1)
        XCTAssertEqual(ScoreEngine.sleepDebt(history: dashboard.history, base: need), 0)   // ohne heute: 9 Nächte, alle ausgeglichen
    }

    func testExtraTonightIsLimitedToOneHour() {
        XCTAssertEqual(ScoreEngine.debtExtra(0), 0)
        XCTAssertEqual(ScoreEngine.debtExtra(2 * 3600), 1800)
        XCTAssertEqual(ScoreEngine.debtExtra(8 * 3600), 3600)
        XCTAssertEqual(ScoreEngine.debtExtra(-5), 0)
    }

    func testNapsCountHalfFromTenMinutesAndAreCapped() {
        XCTAssertEqual(ScoreEngine.napCredit(0), 0)
        XCTAssertEqual(ScoreEngine.napCredit(9 * 60), 0)
        XCTAssertEqual(ScoreEngine.napCredit(40 * 60), 20 * 60)
        XCTAssertEqual(ScoreEngine.napCredit(5 * 3600), 45 * 60)
        // Ein Nickerchen senkt den Nachtbedarf nicht (07-studien.md, K).
        XCTAssertEqual(ScoreEngine.sleepNeed(strain: 0, debt: 0, base: need), need)
    }

    func testNapReducesDebtButAloneCreatesNoNight() {
        var history = (0..<10).map { night(9 - $0, hours: 6.75) }
        let before = ScoreEngine.sleepDebt(history: history, base: need)
        history[9].napSeconds = 60 * 60   // +30 min Gutschrift bei Gewicht 1
        XCTAssertEqual(ScoreEngine.sleepDebt(history: history, base: need), before - 1800, accuracy: 1)
        var napOnly = DayMetrics(date: today)
        napOnly.napSeconds = 3600
        XCTAssertEqual(ScoreEngine.sleepNights([napOnly], days: 14).count, 0)
    }
}
