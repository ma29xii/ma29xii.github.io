import XCTest
@testable import Forma

final class LoadTrendTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    private func days(count: Int, load: (Int) -> Double) -> [DayMetrics] {
        (0..<count).map { offset in DayMetrics(date: today.adding(days: -offset), activeEnergy: load(offset)) }
    }

    func testSteadyLoadGivesRatioOne() throws {
        let result = try XCTUnwrap(LoadTrend.evaluate(days: days(count: 40) { _ in 500 }, endingAt: today))
        XCTAssertEqual(result.ratio, 1, accuracy: 0.001)
        XCTAssertEqual(result.zone.title, "Im Rahmen")
    }

    func testLoadSpikeRaisesRatio() throws {
        let history = days(count: 40) { $0 < 3 ? 1_500 : 500 }
        let result = try XCTUnwrap(LoadTrend.evaluate(days: history, endingAt: today))
        XCTAssertGreaterThan(result.ratio, 1.3)
    }

    func testRestDaysLowerTheLoad() throws {
        let history = days(count: 40) { $0 < 7 ? 0 : 500 }   // eine Woche Pause
        let result = try XCTUnwrap(LoadTrend.evaluate(days: history, endingAt: today))
        XCTAssertLessThan(result.ratio, 0.8)
        XCTAssertEqual(result.zone.title, "Niedrig")
    }

    func testNeedsFourWeeksOfHistory() {
        XCTAssertNil(LoadTrend.evaluate(days: days(count: 20) { _ in 500 }, endingAt: today))
        XCTAssertNil(LoadTrend.evaluate(days: [], endingAt: today))
    }

    func testZoneBoundaries() {
        XCTAssertEqual(LoadTrend.Zone(ratio: 0.79), .low)
        XCTAssertEqual(LoadTrend.Zone(ratio: 0.8), .inRange)
        XCTAssertEqual(LoadTrend.Zone(ratio: 1.3), .raised)
        XCTAssertEqual(LoadTrend.Zone(ratio: 1.5), .raised)
        XCTAssertEqual(LoadTrend.Zone(ratio: 1.51), .high)
    }

    func testNoLoadAtAllHidesTheRatio() {
        XCTAssertNil(LoadTrend.evaluate(days: days(count: 40) { _ in 0 }, endingAt: today))
    }
}
