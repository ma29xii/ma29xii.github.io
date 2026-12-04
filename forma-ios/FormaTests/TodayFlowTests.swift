import XCTest
@testable import Forma

/// Today 5B: Tagesfluss, „Nur das Nächste“, sechs Standardkacheln mit Migration, verzeihende Serie.
final class TodayFlowTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func date(_ hour: Double, day: Int = 20) -> Date {
        let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: day))!
        return start.addingTimeInterval(hour * 3600)
    }

    // MARK: Tagesfluss

    func testDayRiverPlacesMarksAsFractionOfTheDay() throws {
        let model = DayRiverModel.make(
            day: date(12), now: date(18),
            sleep: DateInterval(start: date(-1.5), end: date(6)),
            workouts: [DateInterval(start: date(7), end: date(8))],
            stress: [DateInterval(start: date(10), end: date(11)), DateInterval(start: date(11), end: date(12)),
                     DateInterval(start: date(15), end: date(16))],
            meals: [date(12), date(-2), date(30)], calendar: calendar)
        let sleep = model.marks.filter { $0.kind == .sleep }
        XCTAssertEqual(sleep.count, 1)
        XCTAssertEqual(sleep[0].start, 0, "Schlaf der Vornacht beginnt am Tagesrand")
        XCTAssertEqual(sleep[0].end, 0.25, accuracy: 1e-9)
        XCTAssertEqual(model.marks.filter { $0.kind == .stress }.count, 2, "benachbarte Stundenfelder werden zu einem Block")
        XCTAssertEqual(model.marks.filter { $0.kind == .meal }.map(\.start), [0.5], "Mahlzeiten anderer Tage fehlen")
        XCTAssertEqual(try XCTUnwrap(model.now), 0.75, accuracy: 1e-9)
    }

    func testDayRiverWithoutDataAndNowOutsideDay() {
        let model = DayRiverModel.make(day: date(12), now: date(12, day: 22), sleep: nil, workouts: [], stress: [],
                                       meals: [], calendar: calendar)
        XCTAssertTrue(model.marks.isEmpty)
        XCTAssertNil(model.now)
        XCTAssertEqual(DayRiver.spoken(model), "Noch keine Marken")
    }

    // MARK: Kacheln

    func testStandardShowsSixTilesPlusSelfHidingOnes() {
        let visible = Set(TileArrangement<TodayTile>.standard.visible)
        let six: Set<TodayTile> = [.healthMonitor, .stress, .energy, .metrics, .sleepPlan, .hydration]
        XCTAssertTrue(six.isSubset(of: visible))
        XCTAssertEqual(visible.subtracting(six), [.bodyWeather, .energyCurve, .coach, .weekly, .mission, .autoWorkout, .experiment, .weekPlan, .bodySignals, .sleepDebt, .periodReview, .morningDial, .illness, .alcoholEffect, .recoveryIndex, .readiness])
    }

    func testMigrationCopiesCustomArrangementOnceAndLeavesDefaultsAlone() throws {
        let name = "forma.test.todayflow.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        TodayTile.migrateStorage(in: defaults)
        XCTAssertNil(defaults.object(forKey: TodayTile.storageKey), "ohne Anpassung gilt der neue Standard")

        defaults.set("coach,metrics|food", forKey: TodayTile.legacyStorageKey)
        TodayTile.migrateStorage(in: defaults)
        XCTAssertEqual(defaults.string(forKey: TodayTile.storageKey), "coach,metrics|food")

        defaults.set("metrics|", forKey: TodayTile.storageKey)
        TodayTile.migrateStorage(in: defaults)
        XCTAssertEqual(defaults.string(forKey: TodayTile.storageKey), "metrics|", "neuere Wahl wird nicht überschrieben")
    }

    // MARK: Serie

    private func days(missed: Set<Int>, count: Int = 41) -> [DayMetrics] {
        let today = calendar.startOfDay(for: date(12))
        return (0..<count).reversed().map { offset in
            DayMetrics(date: calendar.date(byAdding: .day, value: -offset, to: today)!,
                       steps: missed.contains(offset) ? 1_000 : 12_000)
        }
    }

    func testStreakWithoutForgivingBreaksAtMissedDay() {
        let result = GoalStreak.current(endingAt: date(12), history: days(missed: [3]), calendar: calendar)
        XCTAssertEqual(result.days, 3)
        XCTAssertFalse(result.usedGraceDay)
    }

    func testForgivingStreakSkipsOneMissedDayWithoutCountingIt() {
        let result = GoalStreak.current(endingAt: date(12), history: days(missed: [3]), calendar: calendar, forgiving: true)
        // Die ältesten 7 Tage haben zu wenig Vorgeschichte für ein Schrittziel und gelten als nicht erreicht.
        XCTAssertEqual(result.days, 41 - 7 - 1, "alle Tage mit Ziel außer dem verziehenen")
        XCTAssertTrue(result.usedGraceDay)
    }

    func testOnlyOneGraceDayPerWeek() {
        let result = GoalStreak.current(endingAt: date(12), history: days(missed: [3, 5]), calendar: calendar, forgiving: true)
        XCTAssertEqual(result.days, 4, "heute, gestern, vorgestern und Tag 4; der zweite verpasste Tag innerhalb von sieben Tagen beendet die Serie")
    }

    func testGraceDaysSevenApartBothForgiven() {
        let result = GoalStreak.current(endingAt: date(12), history: days(missed: [2, 9]), calendar: calendar, forgiving: true)
        XCTAssertEqual(result.days, 41 - 7 - 2, "alle Tage mit Ziel außer den beiden verziehenen")
    }

    func testDayRiverHitTestPicksNearestMarkAndPointsWin() {
        let model = DayRiverModel.make(
            day: date(12), now: date(12),
            sleep: DateInterval(start: date(-1), end: date(6)), workouts: [DateInterval(start: date(18), end: date(19))],
            stress: [], meals: [date(6.5)], calendar: calendar)
        XCTAssertEqual(model.kinds, [.sleep, .workout, .meal])
        XCTAssertEqual(model.kind(at: 0.1), .sleep)
        XCTAssertEqual(model.kind(at: 0.77), .workout)
        XCTAssertEqual(model.kind(at: 6.5 / 24), .meal, "Mahlzeit liegt knapp hinter dem Schlaf und gewinnt")
        XCTAssertNil(model.kind(at: 0.5), "zu weit von jeder Marke")
    }
}
