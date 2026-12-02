import XCTest
@testable import Forma

final class StepsDaytimeTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func hour(_ h: Int, steps: Double?) -> HourlyMetrics {
        let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: h))!
        return HourlyMetrics(start: start, end: start.addingTimeInterval(3600), steps: steps)
    }

    private func now(_ h: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: h, minute: 30))! }

    func testNoStepsMeansNoModel() {
        XCTAssertNil(StepsByDaytime.make(hours: [hour(9, steps: 0)], now: now(15), calendar: calendar))
    }

    func testBlocksAndActiveHours() throws {
        let hours = [hour(7, steps: 400), hour(9, steps: 1_000), hour(10, steps: 100), hour(14, steps: 600), hour(19, steps: 300)]
        let model = try XCTUnwrap(StepsByDaytime.make(hours: hours, now: now(20), calendar: calendar))
        XCTAssertEqual(model.blocks.map(\.steps), [0, 1_500, 600, 300])
        XCTAssertEqual(model.activeHours, 3, "9, 14 und 19 Uhr; 10 Uhr bleibt unter 250")
        XCTAssertEqual(model.observedHours, 12, "8 bis 19 Uhr sind abgeschlossen")
    }

    func testLongestStillRunAndLongPause() throws {
        let hours = [hour(8, steps: 500), hour(9, steps: 10), hour(10, steps: 0), hour(11, steps: 20), hour(12, steps: 600)]
        let model = try XCTUnwrap(StepsByDaytime.make(hours: hours, now: now(13), calendar: calendar))
        XCTAssertEqual(model.longestStill, 9..<12)
        XCTAssertTrue(model.hasLongStill)
        XCTAssertEqual(model.stillText, "Längste Pause: 9–12 Uhr (3 Std.)")
    }

    func testRunningHourDoesNotCountAsPause() throws {
        let model = try XCTUnwrap(StepsByDaytime.make(hours: [hour(8, steps: 500)], now: now(9), calendar: calendar))
        XCTAssertNil(model.longestStill)
        XCTAssertEqual(model.observedHours, 1)
    }
}
