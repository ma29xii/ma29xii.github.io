import XCTest
@testable import Forma

final class SleepPlanTierTests: XCTestCase {
    private let base = ScoreEngine.sleepNeed(strain: 0, debt: 0)

    func testMeasuredTierKeepsTheMeasuredValueWithoutBadge() {
        let need = SleepPlanner().need(measured: 8.5 * 3600)
        XCTAssertEqual(need, SleepPlanner.Need(duration: 8.5 * 3600, tier: .measured))
        XCTAssertNil(need.tier.badge)
    }

    func testNoDataFallsBackToBaseNeed() {
        let need = SleepPlanner().need(measured: nil)
        XCTAssertEqual(need, SleepPlanner.Need(duration: base, tier: .estimated))
        XCTAssertEqual(need.tier.badge, "Basis")
    }

    func testImplausibleMeasurementFallsBackToBaseNeed() {
        for value in [TimeInterval.nan, .infinity, 0, -3600, 14 * 3600, 40 * 3600] {
            XCTAssertEqual(SleepPlanner().need(measured: value).tier, .estimated, "\(value)")
        }
    }

    func testManualValueBeatsMeasurementAndEstimate() {
        let plan = SleepPlanner(manualNeedMinutes: 9 * 60)
        for measured in [nil, 8 * 3600] as [TimeInterval?] {
            let need = plan.need(measured: measured)
            XCTAssertEqual(need, SleepPlanner.Need(duration: 9 * 3600, tier: .manual))
            XCTAssertEqual(need.tier.badge, "Manuell")
        }
    }

    func testOutOfRangeManualValueIsIgnoredAndCanBeReset() {
        XCTAssertNil(SleepPlanner(manualNeedMinutes: 30).manualNeedMinutes)
        XCTAssertNil(SleepPlanner(manualNeedMinutes: 13 * 60).manualNeedMinutes)
        var plan = SleepPlanner(manualNeedMinutes: 8 * 60)
        plan.setManualNeedMinutes(2000)
        XCTAssertNil(plan.manualNeedMinutes)
        plan.setManualNeedMinutes(7 * 60)
        plan.setManualNeedMinutes(nil)
        XCTAssertEqual(plan.need(measured: nil).tier, .estimated)
    }

    func testManualValueSurvivesStorageAndOldPlansStillLoad() throws {
        let plan = SleepPlanner(workdayWake: 7 * 60, manualNeedMinutes: 8 * 60 + 15)
        let restored = SleepPlanner.restore(try XCTUnwrap(plan.encoded()), fallback: SleepPlanner())
        XCTAssertEqual(restored.manualNeedMinutes, 8 * 60 + 15)

        let old = Data(#"{"workdayWake":420,"freeDayWake":480,"workdays":[2]}"#.utf8)
        let loaded = SleepPlanner.restore(old, fallback: SleepPlanner(workdayWake: 1))
        XCTAssertEqual(loaded.workdayWake, 420)
        XCTAssertNil(loaded.manualNeedMinutes)

        let tampered = Data(#"{"workdayWake":420,"freeDayWake":480,"workdays":[2],"manualNeedMinutes":5}"#.utf8)
        XCTAssertNil(SleepPlanner.restore(tampered, fallback: SleepPlanner()).manualNeedMinutes)
    }

    func testPlanAlwaysYieldsABedtimeWithoutAnyData() throws {
        let plan = SleepPlanner(workdayWake: 7 * 60)
        let need = plan.need(measured: nil)
        let window = try XCTUnwrap(plan.window(wakingOn: date(11, 23), sleepNeed: need.duration, calendar: calendar))
        XCTAssertEqual(window.wake.timeIntervalSince(window.bed), base)
    }

    func testThreeOfSevenNightsAreNotEnoughForMeasuredTier() {
        let history = (13...19).map { day in
            DayMetrics(date: date(11, day),
                       sleep: day % 2 == 0 ? SleepNight(start: date(11, day - 1, 23), end: date(11, day, 6),
                                                         segments: [], reportedAsleep: 7 * 3600) : nil)
        }
        XCTAssertEqual(history.filter { $0.sleep != nil }.count, 3)
        let scores = ScoreEngine.scores(today: DayMetrics(date: date(11, 20), activeEnergy: 900), history: history)
        let measured = CoachEngine.measuredSleepNeed(scores, strainAvailable: true, history: history)
        XCTAssertNil(measured)
        XCTAssertEqual(SleepPlanner().need(measured: measured).tier, .estimated)
    }

    /// Die Schuld bestimmt nur den Zuschlag (höchstens 1 h); ein hoher Schuldwert macht den Bedarf nicht ungültig.
    /// Ungültig ist nur ein Bedarf außerhalb von 0 bis 14 h.
    func testImplausibleSleepNeedGivesNoMeasurementButStillAPlan() {
        var scores = ScoreEngine.scores(today: DayMetrics(date: date(11, 20), activeEnergy: 900), history: [])
        scores.sleepNeed = 15 * 3600
        scores.sleepDebt = 8 * 24 * 3600
        let history = (13...19).map { day in
            DayMetrics(date: date(11, day),
                       sleep: SleepNight(start: date(11, day - 1, 23), end: date(11, day, 6),
                                         segments: [], reportedAsleep: 7 * 3600))
        }
        let measured = CoachEngine.measuredSleepNeed(scores, strainAvailable: true, history: history)
        XCTAssertNil(measured)
        XCTAssertEqual(SleepPlanner().need(measured: measured).duration, base)
    }

    func testHugeSleepDebtDoesNotInvalidateTheMeasuredNeed() {
        var scores = ScoreEngine.scores(today: DayMetrics(date: date(11, 20), activeEnergy: 900), history: [])
        scores.sleepNeed = 8 * 3600
        scores.sleepDebt = 8 * 24 * 3600
        let history = (13...19).map { day in
            DayMetrics(date: date(11, day),
                       sleep: SleepNight(start: date(11, day - 1, 23), end: date(11, day, 6),
                                         segments: [], reportedAsleep: 7 * 3600))
        }
        XCTAssertEqual(CoachEngine.measuredSleepNeed(scores, strainAvailable: true, history: history), 8 * 3600)
    }

    func testReminderWindowExistsWithBaseNeed() throws {
        let plan = SleepPlanner(workdayWake: 7 * 60)
        let need = plan.need(measured: nil)
        let reminder = try XCTUnwrap(plan.nextReminderWindow(after: date(11, 23, 1), sleepNeed: need.duration,
                                                             calendar: calendar))
        XCTAssertEqual(reminder.wake, date(11, 24, 7))
        XCTAssertEqual(reminder.bed, reminder.wake.addingTimeInterval(-base))
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }
}
