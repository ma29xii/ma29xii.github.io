import XCTest
@testable import Forma

final class F6SmartTilesTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date {
        calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!)
    }

    func testReadinessFollowsRecovery() {
        XCTAssertEqual(ReadinessAdvice.make(recovery: 80)?.kind, .hard)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 80)?.strain, 35...55)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 50)?.kind, .normal)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 50)?.rangeText, "25–40")
        XCTAssertEqual(ReadinessAdvice.make(recovery: 25)?.kind, .easy)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 10)?.kind, .rest)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 10)?.rangeText, "unter 10")
        XCTAssertNil(ReadinessAdvice.make(recovery: nil))
    }

    func testFightingBodyMeansRestDay() {
        XCTAssertEqual(ReadinessAdvice.make(recovery: 85, illness: .fighting)?.kind, .rest)
        XCTAssertEqual(ReadinessAdvice.make(recovery: 85, illness: .watch)?.kind, .hard)
    }

    private func sleepDays(nights: Int, hours: Double) -> [DayMetrics] {
        (0..<nights).map { index in
            let date = today.adding(days: -(nights - index))
            return DayMetrics(date: date, sleep: SleepNight(start: date.addingTimeInterval(-hours * 3600 + 7 * 3600),
                                                            end: date.addingTimeInterval(7 * 3600),
                                                            segments: [], reportedAsleep: hours * 3600))
        }
    }

    func testSleepDebtNeedsFiveNights() throws {
        XCTAssertNil(SleepDebtInfo.make(history: sleepDays(nights: 4, hours: 6)))
        XCTAssertEqual(SleepDebtInfo.make(history: sleepDays(nights: 5, hours: 6))?.isRough, true)
        let info = try XCTUnwrap(SleepDebtInfo.make(history: sleepDays(nights: 14, hours: 6)))
        XCTAssertEqual(info.debt, ScoreEngine.sleepDebtCap, accuracy: 1)   // 14 × 1,75 h Defizit, gewichtet, gedeckelt
        XCTAssertEqual(info.extraTonight, 3600, accuracy: 1)
        XCTAssertTrue(info.hasExtra)
    }

    func testNoDebtMeansNoEarlierBedtime() throws {
        let info = try XCTUnwrap(SleepDebtInfo.make(history: sleepDays(nights: 14, hours: 8)))
        XCTAssertEqual(info.debt, 0)
        XCTAssertFalse(info.hasExtra)
    }

    func testCalmTimeSkipsGaps() throws {
        let start = today
        func slot(_ hour: Int, _ value: Double?) -> StressSlot {
            StressSlot(start: start.addingTimeInterval(Double(hour) * 3600),
                       end: start.addingTimeInterval(Double(hour + 1) * 3600), value: value)
        }
        let slots = [slot(8, 0.4), slot(9, 0.6), slot(10, nil), slot(11, nil), slot(12, 1.5), slot(13, 2.5)]
        let info = try XCTUnwrap(CalmTimeInfo.make(slots: slots))
        XCTAssertEqual(info.calm, 7200)
        XCTAssertEqual(info.medium, 3600)
        XCTAssertEqual(info.stressed, 3600)
        XCTAssertEqual(info.measured, 14400)
        XCTAssertNil(CalmTimeInfo.make(slots: [slot(10, nil)]))
        XCTAssertNil(CalmTimeInfo.make(slots: []))
    }

    private func stepDays(todaySteps: Double) -> [DayMetrics] {
        (0...40).reversed().map { offset in
            let steps: Double
            switch offset {
            case 0: steps = todaySteps
            case 1...4: steps = 12_000
            case 5: steps = 5_000
            default: steps = 10_000
            }
            return DayMetrics(date: today.adding(days: -offset), steps: steps)
        }
    }

    func testStreakCountsDaysInARowIncludingToday() {
        let result = GoalStreak.current(endingAt: today, history: stepDays(todaySteps: 12_000))
        XCTAssertEqual(result.days, 5)
        XCTAssertTrue(result.todayReached)
    }

    func testStreakKeepsYesterdaysCountWhileTodayIsOpen() {
        let result = GoalStreak.current(endingAt: today, history: stepDays(todaySteps: 3_000))
        XCTAssertEqual(result.days, 4)
        XCTAssertFalse(result.todayReached)
    }

    func testStreakIsZeroWithoutData() {
        let result = GoalStreak.current(endingAt: today, history: [])
        XCTAssertEqual(result.days, 0)
        XCTAssertFalse(result.todayReached)
    }

    // „Bereit für“ ist seit der Kachelwahl sichtbar; Erholte Zeit und Serie starten ausgeblendet.
    func testNewTilesAreRegisteredAndStartHidden() {
        let standard = TileArrangement<TodayTile>.standard
        for kind in [TodayTile.calmTime, .streak] {
            XCTAssertTrue(standard.hidden.contains(kind))
        }
        XCTAssertFalse(standard.hidden.contains(.readiness))
        // Körpersignale und Schlafschuld sind an und blenden sich ohne Daten selbst aus.
        XCTAssertFalse(standard.hidden.contains(.bodySignals))
        XCTAssertFalse(standard.hidden.contains(.sleepDebt))
        XCTAssertEqual(TodayTile.bodySignals.title, "Körpersignale")
        XCTAssertEqual(TodayTile.readiness.title, "Bereit für")
        XCTAssertEqual(Set(TodayTile.allCases.map(\.title)).count, TodayTile.allCases.count)
    }

    func testOldStoredArrangementGetsNewTilesAppended() {
        let old = TileArrangement<TodayTile>(storage: "coach,metrics|")
        XCTAssertTrue(old.order.contains(.streak))
        XCTAssertTrue(old.hidden.contains(.streak))
        XCTAssertTrue(old.hidden.contains(.calmTime), "neue Kacheln kommen mit dem Standard dazu")
    }

    func testSignalTilesMigrationShowsThemOnceForStoredArrangements() throws {
        let name = "F6.migration." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("coach,metrics,bodySignals,sleepDebt|bodySignals,sleepDebt", forKey: TodayTile.storageKey)
        TodayTile.showSignalTilesOnce(in: defaults)
        let shown = TileArrangement<TodayTile>(storage: try XCTUnwrap(defaults.string(forKey: TodayTile.storageKey)))
        XCTAssertFalse(shown.hidden.contains(.bodySignals))
        XCTAssertFalse(shown.hidden.contains(.sleepDebt))
        // Danach gilt die eigene Wahl wieder.
        defaults.set("coach,metrics,bodySignals|bodySignals", forKey: TodayTile.storageKey)
        TodayTile.showSignalTilesOnce(in: defaults)
        XCTAssertTrue(TileArrangement<TodayTile>(storage: try XCTUnwrap(defaults.string(forKey: TodayTile.storageKey))).hidden.contains(.bodySignals))
    }
}
