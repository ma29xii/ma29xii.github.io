import XCTest
@testable import Forma

final class RecoveryIndexTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    private func day(_ offset: Int, hrv: Double = 60, rhr: Double = 55, resp: Double = 14) -> DayMetrics {
        let wobble = Double(offset % 3) - 1
        return DayMetrics(date: today.adding(days: -offset), hrv: hrv + 3 * wobble, restingHR: rhr + wobble, respiratoryRate: resp + 0.3 * wobble)
    }

    func testNormalNightIsAroundFifty() throws {
        let history = (1...60).map { day($0) }
        let value = try XCTUnwrap(RecoveryIndex.nightly(day: day(0, hrv: 60, rhr: 55, resp: 14), history: history))
        XCTAssertEqual(value, 50, accuracy: 8)
    }

    func testGoodAndBadNightsMoveTheIndex() throws {
        let history = (1...60).map { day($0) }
        let good = try XCTUnwrap(RecoveryIndex.nightly(day: day(0, hrv: 75, rhr: 52), history: history))
        let bad = try XCTUnwrap(RecoveryIndex.nightly(day: day(0, hrv: 40, rhr: 64), history: history))
        XCTAssertGreaterThan(good, 60)
        XCTAssertLessThan(bad, 30)
    }

    func testNoBaselineGivesNothing() {
        XCTAssertNil(RecoveryIndex.nightly(day: day(0), history: (1...5).map { day($0) }))
        XCTAssertNil(RecoveryIndex.summary(days: (0...5).map { day($0) }, endingAt: today))
    }

    func testSummaryUsesMedianOfFourWeeks() throws {
        let days = (0...120).map { day($0) }
        let summary = try XCTUnwrap(RecoveryIndex.summary(days: days, endingAt: today))
        XCTAssertEqual(summary.current, 50, accuracy: 8)
        XCTAssertNotNil(summary.previous)
        XCTAssertNil(summary.returnDays)   // keine schwachen Nächte, also keine Ereignisse
    }

    func testReturnDaysNeedsThreeEvents() {
        func series(_ values: [Double]) -> [(date: Date, value: Double)] {
            values.enumerated().map { (today.adding(days: $0.offset), $0.element) }
        }
        // Drei Ereignisse: 2, 1 und 3 Tage bis zur Rückkehr.
        let values: [Double] = [50, 30, 40, 50, 50, 30, 50, 50, 30, 38, 40, 50]
        XCTAssertEqual(RecoveryIndex.returnDays(series(values)), 2)
        XCTAssertNil(RecoveryIndex.returnDays(series([50, 30, 50, 30, 50])))
    }
}
