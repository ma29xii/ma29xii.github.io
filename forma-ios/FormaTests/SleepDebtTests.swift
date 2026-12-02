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

    func testShortNightsAddUpAndLongNightsRepayHalf() {
        // 4 Nächte à 6,75 h: 4 × 1 h Defizit.
        let short = (0..<4).map { night(3 - $0, hours: 6.75) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: short), 4 * 3600, accuracy: 1)
        // Danach eine Nacht mit 2 h Überschuss baut 1 h ab.
        XCTAssertEqual(ScoreEngine.sleepDebt(history: short + [night(-1, hours: 9.75)]), 3 * 3600, accuracy: 1)
    }

    func testRepaymentNeverGoesBelowZeroAndDebtIsCapped() {
        let rested = (0..<5).map { night(4 - $0, hours: 10) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: rested), 0)
        let awful = (0..<7).map { night(6 - $0, hours: 4) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: awful), ScoreEngine.sleepDebtCap)
    }

    func testMissingNightsAreSkippedNotCountedAsZero() {
        let history = [night(6, hours: 6.75), night(5, hours: nil), night(4, hours: 6.75), night(3, hours: nil),
                       night(2, hours: 6.75), night(1, hours: 6.75), night(0, hours: nil)]
        XCTAssertEqual(ScoreEngine.sleepDebt(history: history), 4 * 3600, accuracy: 1)
        XCTAssertEqual(ScoreEngine.sleepDebt(history: Array(history.prefix(3))), 0)   // unter vier Nächten keine Schuld
    }

    func testOnlyTheLastSevenCalendarDaysCount() {
        let old = night(20, hours: 3)
        let recent = (0..<4).map { night(3 - $0, hours: 7.75) }
        XCTAssertEqual(ScoreEngine.sleepDebt(history: [old] + recent), 0)
    }

    func testDashboardDayIncludesTonightsPriorNight() {
        let prior = (1...5).map { night($0, hours: 6.75) }
        let day = night(0, hours: 5.75)   // heute Morgen: 2 h Defizit
        let dashboard = DashboardDay(day: day, history: prior)
        XCTAssertEqual(dashboard.sleepDebt, 5 * 3600 + 2 * 3600, accuracy: 1)
        XCTAssertEqual(ScoreEngine.sleepDebt(history: dashboard.history), 5 * 3600, accuracy: 1)   // ohne heute zu wenig
    }

    func testNapsCountHalfAndAreCapped() {
        XCTAssertEqual(ScoreEngine.napCredit(0), 0)
        XCTAssertEqual(ScoreEngine.napCredit(-10), 0)
        XCTAssertEqual(ScoreEngine.napCredit(40 * 60), 20 * 60)
        XCTAssertEqual(ScoreEngine.napCredit(5 * 3600), 45 * 60)   // höchstens 90 min zählen, zur Hälfte
        // Nachtbedarf sinkt höchstens um 45 min.
        let plain = ScoreEngine.sleepNeed(strain: 0, debt: 0)
        XCTAssertEqual(ScoreEngine.sleepNeed(strain: 0, debt: 0, nap: 40 * 60), plain - 20 * 60, accuracy: 1)
        XCTAssertEqual(ScoreEngine.sleepNeed(strain: 0, debt: 0, nap: 8 * 3600), plain - 45 * 60, accuracy: 1)
    }

    func testNapReducesDebtButAloneCreatesNoNight() {
        var short = (0..<4).map { night(3 - $0, hours: 6.75) }
        short[3].napSeconds = 60 * 60   // +30 min Gutschrift
        XCTAssertEqual(ScoreEngine.sleepDebt(history: short), 3.5 * 3600, accuracy: 1)
        var napOnly = DayMetrics(date: today)
        napOnly.napSeconds = 3600
        XCTAssertEqual(ScoreEngine.sleepNightsInWindow([napOnly]).count, 0)
    }

    func testNeedExtraIsLimited() {
        XCTAssertEqual(ScoreEngine.debtExtra(0), 0)
        XCTAssertEqual(ScoreEngine.debtExtra(4 * 3600), 1800)
        XCTAssertEqual(ScoreEngine.debtExtra(-5), 0)
    }
}
