import XCTest
@testable import Forma

final class CoachLearningTests: XCTestCase {
    private let cal = Calendar.forma
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 9))! }

    private func day(_ offset: Int, sleep: Double? = 7 * 3600, steps: Double? = 8000, trained: Bool = false) -> CoachLearning.Day {
        CoachLearning.Day(date: cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now))!,
                          sleep: sleep, steps: steps, trained: trained)
    }

    func testTodayAndEmptyDaysAreNotCounted() {
        let state = CoachLearning.folded(.init(), days: [day(0), day(1, sleep: nil, steps: nil)], now: now)
        XCTAssertEqual(state.days, 0)
    }

    func testEachDayCountsOnlyOnce() {
        let days = (1...10).map { day($0) }
        let once = CoachLearning.folded(.init(), days: days, now: now)
        let twice = CoachLearning.folded(once, days: days, now: now)
        XCTAssertEqual(once.days, 10)
        XCTAssertEqual(twice, once)
    }

    func testAveragesNeedEnoughNights() {
        let few = CoachLearning.folded(.init(), days: (1...3).map { day($0) }, now: now)
        XCTAssertNil(few.averageSleep)
        let enough = CoachLearning.folded(.init(), days: (1...8).map { day($0) }, now: now)
        XCTAssertEqual(enough.averageSleep ?? 0, 7 * 3600, accuracy: 1)
        XCTAssertEqual(enough.averageSteps, 8000)
    }

    func testLearnsTrainingRhythmAndWeekdays() {
        // 28 Tage, trainiert jeden zweiten Tag, Muster fest am Wochentag: Mo, Mi, Fr.
        let days = (1...28).map { offset -> CoachLearning.Day in
            let date = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now))!
            let weekday = (cal.component(.weekday, from: date) + 5) % 7
            return CoachLearning.Day(date: date, sleep: 7 * 3600, steps: 6000, trained: [0, 2, 4].contains(weekday))
        }
        let state = CoachLearning.folded(.init(), days: days, now: now)
        XCTAssertEqual(state.sessionsPerWeek, 3)
        XCTAssertEqual(Set(state.preferredWeekdays), [0, 2, 4])
    }

    func testNothingLearnedBeforeTwoWeeks() {
        let state = CoachLearning.folded(.init(), days: (1...10).map { day($0, trained: true) }, now: now)
        XCTAssertNil(state.sessionsPerWeek)
        XCTAssertTrue(state.preferredWeekdays.isEmpty)
    }

    func testLinesAppearFromSevenDaysAndStayHonest() {
        XCTAssertTrue(CoachLearning.lines(CoachLearning.folded(.init(), days: (1...3).map { day($0) }, now: now)).isEmpty)
        let lines = CoachLearning.lines(CoachLearning.folded(.init(), days: (1...9).map { day($0) }, now: now))
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].contains("9 Tagen"))
    }

    func testRecomputesFromLast56DaysAndPicksUpLateDays() {
        let early = (10...30).map { day($0) }
        let first = CoachLearning.computed(days: early, now: now)
        XCTAssertEqual(first.days, 21)
        // Nachgelieferte, ältere Tage zählen beim nächsten Rechnen mit (kein Zähler, der sie ausschließt).
        let late = CoachLearning.computed(days: early + (31...40).map { day($0) }, now: now)
        XCTAssertEqual(late.days, 31)
        // Älter als 56 Tage zählt nicht.
        XCTAssertEqual(CoachLearning.computed(days: [day(60), day(80)], now: now).days, 0)
    }

    func testCorrectedDayReplacesPartialValue() {
        let partial = CoachLearning.computed(days: (1...8).map { $0 == 1 ? day($0, steps: 100) : day($0) }, now: now)
        let full = CoachLearning.computed(days: (1...8).map { day($0) }, now: now)
        XCTAssertLessThan(partial.averageSteps ?? 0, full.averageSteps ?? 0)
        XCTAssertEqual(full.averageSteps, 8000)
    }

    func testResetIgnoresEarlierDays() {
        let reset = CoachLearning.dayKey(cal.date(byAdding: .day, value: -5, to: now)!)
        let learned = CoachLearning.computed(days: (1...20).map { day($0) }, now: now, ignoringUpTo: reset)
        XCTAssertEqual(learned.days, 4)
    }

    func testPlannerPrefersLearnedWeekdays() {
        let start = WeekPlanner.weekStart(for: now)
        let input = WeekPlanner.Input(weekStart: start, recovery: 70, sleepDebtHours: 0, historyDays: 30, busyMinutes: nil,
                                      sessionsPerWeek: 3, preferredWeekdays: [1, 3, 5])
        let trainDays = WeekPlanner.plan(input).days.enumerated().filter { if case .train = $0.element.kind { true } else { false } }.map(\.offset)
        XCTAssertEqual(trainDays, [1, 3, 5])
    }
}
