import XCTest
@testable import Forma

final class DayModeTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func day(_ number: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: number))!
    }

    func testDefaultsToActiveAndFollowsLastSwitch() {
        var log = DayModeLog()
        XCTAssertEqual(log.mode(on: day(10), calendar: calendar), .active)
        log.set(.vacation, on: day(12), calendar: calendar)
        log.set(.active, on: day(15), calendar: calendar)
        XCTAssertEqual(log.mode(on: day(11), calendar: calendar), .active)
        XCTAssertEqual(log.mode(on: day(13), calendar: calendar), .vacation)
        XCTAssertEqual(log.mode(on: day(20), calendar: calendar), .active)
        XCTAssertEqual(log.pausedDays(from: day(10), to: day(20), calendar: calendar), [day(12), day(13), day(14)])
    }

    func testSettingTheSameModeAgainAddsNoSwitch() {
        var log = DayModeLog()
        log.set(.sick, on: day(12), calendar: calendar)
        log.set(.sick, on: day(13), calendar: calendar)
        XCTAssertEqual(log.switches.count, 1)
        log.set(.active, on: day(12), calendar: calendar)
        XCTAssertTrue(log.switches.isEmpty, "gleicher Tag ersetzt den Wechsel")
    }

    func testEncodingRoundTripAndGarbageIsIgnored() {
        var log = DayModeLog()
        log.set(.vacation, on: day(12), calendar: calendar)
        log.set(.sick, on: day(15), calendar: calendar)
        let text = log.encoded(calendar: calendar)
        XCTAssertEqual(text, "2026-11-12:vacation,2026-11-15:sick")
        XCTAssertEqual(DayModeLog(encoded: text, calendar: calendar), log)
        XCTAssertTrue(DayModeLog(encoded: "müll,2026-11-12:x", calendar: calendar).switches.isEmpty)
    }

    func testStoreWritesToGivenDefaults() throws {
        let name = "forma.test.daymode.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        DayModeStore.set(.sick, on: day(12), in: defaults, calendar: calendar)
        XCTAssertEqual(DayModeStore.load(in: defaults, calendar: calendar).mode(on: day(13), calendar: calendar), .sick)
    }

    func testPausedDaysDoNotBreakOrCountTheStreak() {
        let today = day(20)
        let history = (0..<41).reversed().map { offset in
            DayMetrics(date: calendar.date(byAdding: .day, value: -offset, to: today)!,
                       steps: [3, 4].contains(offset) ? 1_000 : 12_000)
        }
        let paused: Set<Date> = [calendar.date(byAdding: .day, value: -3, to: today)!,
                                 calendar.date(byAdding: .day, value: -4, to: today)!]
        let broken = GoalStreak.current(endingAt: today, history: history, calendar: calendar)
        XCTAssertEqual(broken.days, 3)
        let kept = GoalStreak.current(endingAt: today, history: history, calendar: calendar, pausedDays: paused)
        XCTAssertGreaterThan(kept.days, broken.days, "Urlaubstage brechen die Serie nicht")
    }
}
