import XCTest
@testable import Forma

final class DayPickerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func day(_ number: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: number, hour: hour))!
    }

    func testNoSelectionMeansToday() {
        XCTAssertEqual(DayPickerRules.shown(nil, today: day(20, hour: 15), oldest: day(10), calendar: calendar), day(20))
    }

    func testSelectionIsClampedToOldestAndToday() {
        XCTAssertEqual(DayPickerRules.shown(day(1), today: day(20), oldest: day(10), calendar: calendar), day(10))
        XCTAssertEqual(DayPickerRules.shown(day(25), today: day(20), oldest: day(10), calendar: calendar), day(20))
    }

    func testStepsBackAndReturnsNilOnToday() {
        let back = DayPickerRules.step(nil, by: -1, today: day(20), oldest: day(10), calendar: calendar)
        XCTAssertEqual(back, day(19))
        XCTAssertNil(DayPickerRules.step(back, by: 1, today: day(20), oldest: day(10), calendar: calendar))
        XCTAssertNil(DayPickerRules.step(nil, by: 1, today: day(20), oldest: day(10), calendar: calendar), "nicht in die Zukunft")
    }

    func testCannotGoBeforeOldest() {
        XCTAssertTrue(DayPickerRules.canGoBack(day(11), today: day(20), oldest: day(10), calendar: calendar))
        XCTAssertFalse(DayPickerRules.canGoBack(day(10), today: day(20), oldest: day(10), calendar: calendar))
        XCTAssertEqual(DayPickerRules.step(day(10), by: -1, today: day(20), oldest: day(10), calendar: calendar), day(10))
    }

    func testTitles() {
        XCTAssertEqual(DayPickerRules.title(for: day(20, hour: 9), today: day(20, hour: 18), calendar: calendar), "Heute")
        XCTAssertEqual(DayPickerRules.title(for: day(19), today: day(20), calendar: calendar), "Gestern")
    }

    func testHubImagesFindDayAndOldest() {
        let images = HubDayImages(days: [DayMetrics(date: day(12), steps: 100), DayMetrics(date: day(14), steps: 300)],
                                  calendar: calendar)
        XCTAssertEqual(images.metrics(on: day(14, hour: 8))?.steps, 300)
        XCTAssertNil(images.metrics(on: day(13)))
        XCTAssertEqual(images.oldest, day(12))
    }

    func testSwipeDirectionAndVerticalScrollIsIgnored() {
        XCTAssertEqual(DayPickerRules.swipeStep(dx: 120, dy: 10), -1, "nach rechts = Vortag")
        XCTAssertEqual(DayPickerRules.swipeStep(dx: -120, dy: -20), 1, "nach links = nächster Tag")
        XCTAssertNil(DayPickerRules.swipeStep(dx: 40, dy: 0), "zu kurz")
        XCTAssertNil(DayPickerRules.swipeStep(dx: 100, dy: 90), "überwiegend senkrecht = Scrollen")
    }
}
