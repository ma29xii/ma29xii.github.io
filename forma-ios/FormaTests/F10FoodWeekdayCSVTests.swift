import XCTest
@testable import Forma

/// F10: kcal-Ziel je Wochentag und CSV-Export des Tagebuchs.
final class F10FoodWeekdayCSVTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// 10. Januar 2027 ist ein Sonntag.
    private var sunday: Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12))! }

    func testOffsetsFallBackToZeroAndClamp() {
        XCTAssertEqual(FoodWeekdayGoal.offsets(""), Array(repeating: 0, count: 7))
        XCTAssertEqual(FoodWeekdayGoal.offsets("100,abc,,5000"), [100, 0, 0, 1_000, 0, 0, 0])
    }

    func testEncodeRoundTrips() {
        let values: [Double] = [300, 0, -200, 0, 0, 0, 150]
        XCTAssertEqual(FoodWeekdayGoal.offsets(FoodWeekdayGoal.encode(values)), values)
    }

    func testTargetShiftsOnTheRightWeekdayOnly() {
        let raw = FoodWeekdayGoal.encode([300, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(FoodWeekdayGoal.adjusted(2_000, on: sunday, raw: raw, calendar: calendar), 2_300)
        let monday = sunday.addingTimeInterval(86_400)
        XCTAssertEqual(FoodWeekdayGoal.adjusted(2_000, on: monday, raw: raw, calendar: calendar), 2_000)
    }

    func testTargetNeverDropsBelowTheFloor() {
        let raw = FoodWeekdayGoal.encode([-1_000, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(FoodWeekdayGoal.adjusted(1_200, on: sunday, raw: raw, calendar: calendar), FoodWeekdayGoal.floor)
    }

    func testCSVHasHeaderRowsAndGermanDecimals() throws {
        let entry = try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: 350.5, name: "Müsli; mit \"Obst\"", meal: .breakfast, date: sunday))
        let lines = FoodCSV.export([entry], calendar: calendar).split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0].split(separator: ";").count, FoodCSV.header.count)
        XCTAssertTrue(lines[1].hasPrefix("2027-01-10 12:00;"))
        XCTAssertTrue(lines[1].contains("\"Müsli; mit \"\"Obst\"\"\""), "Trenner und Anführungszeichen maskiert")
        XCTAssertTrue(lines[1].contains("350,5"))
    }

    func testCSVNeutralizesFormulas() throws {
        let entry = try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: 100, name: "=SUMME(A1)", meal: .snack, date: sunday))
        XCTAssertTrue(FoodCSV.export([entry], calendar: calendar).contains(";'=SUMME(A1);"))
    }

    func testEmptyDiaryStillHasTheHeader() {
        XCTAssertEqual(FoodCSV.export([], calendar: calendar).split(separator: "\n").count, 1)
    }
}
