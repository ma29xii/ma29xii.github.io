import XCTest
@testable import Forma

final class BackgroundScheduleTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour, minute: minute))!
    }

    func testMorningRetriesSoon() {
        XCTAssertEqual(BackgroundRefresh.earliestStart(after: date(7), calendar: calendar), date(7, 30))
    }

    func testDaytimeWaitsAtMostThreeHours() {
        XCTAssertEqual(BackgroundRefresh.earliestStart(after: date(14), calendar: calendar), date(17))
    }

    func testLateEveningWaitsForNextMorning() {
        let next = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 5, minute: 30))!
        XCTAssertEqual(BackgroundRefresh.earliestStart(after: date(23, 30), calendar: calendar), next)
    }
}
