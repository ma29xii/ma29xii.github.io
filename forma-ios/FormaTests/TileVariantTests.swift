import XCTest
@testable import Forma

/// Regeln der neuen Today-Kacheln (Auswahl vom 03.12.).
final class TileVariantTests: XCTestCase {
    func testFilledDropsRoundAndCap() {
        XCTAssertEqual(TileVariantRules.filledDrops(total: 1_500, goal: 2_500), 5)
        XCTAssertEqual(TileVariantRules.filledDrops(total: 0, goal: 2_500), 0)
        XCTAssertEqual(TileVariantRules.filledDrops(total: 9_000, goal: 2_500), 8)
        XCTAssertEqual(TileVariantRules.filledDrops(total: 500, goal: 0), 0)
        XCTAssertEqual(TileVariantRules.filledDrops(total: .nan, goal: 2_500), 0)
    }

    func testCountdownFractionAndText() {
        XCTAssertEqual(TileVariantRules.countdownFraction(minutesUntilBed: 480), 0, accuracy: 0.0001)
        XCTAssertEqual(TileVariantRules.countdownFraction(minutesUntilBed: 240), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TileVariantRules.countdownFraction(minutesUntilBed: -30), 1)
        XCTAssertEqual(TileVariantRules.countdownFraction(minutesUntilBed: 900), 0)
        XCTAssertEqual(TileVariantRules.countdownText(minutesUntilBed: 190), "3:10")
        XCTAssertEqual(TileVariantRules.countdownText(minutesUntilBed: 5), "0:05")
        XCTAssertEqual(TileVariantRules.countdownText(minutesUntilBed: 0), "jetzt")
        XCTAssertEqual(TileVariantRules.countdownText(minutesUntilBed: -10), "jetzt")
    }

    func testGaugeFractionClamps() {
        XCTAssertEqual(TileVariantRules.gaugeFraction(stress: 1.5), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TileVariantRules.gaugeFraction(stress: -1), 0)
        XCTAssertEqual(TileVariantRules.gaugeFraction(stress: 7), 1)
        XCTAssertEqual(TileVariantRules.gaugeFraction(stress: .nan), 0)
    }

    func testCalmSegmentsMergeNeighboursAndSkipStressedAndMissing() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000).startOfDay
        func slot(_ hour: Int, _ value: Double?) -> StressSlot {
            StressSlot(start: start.addingTimeInterval(Double(hour) * 3600),
                       end: start.addingTimeInterval(Double(hour + 1) * 3600), value: value)
        }
        let segments = TileVariantRules.calmSegments(
            slots: [slot(0, 0.2), slot(1, 0.5), slot(2, 2.5), slot(3, nil), slot(4, 0.1)], dayStart: start)
        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].lowerBound, 0, accuracy: 0.0001)
        XCTAssertEqual(segments[0].upperBound, 2.0 / 24, accuracy: 0.0001)
        XCTAssertEqual(segments[1].lowerBound, 4.0 / 24, accuracy: 0.0001)
        XCTAssertTrue(TileVariantRules.calmSegments(slots: [], dayStart: start).isEmpty)
    }

    func testWeekBarsAndAverage() {
        XCTAssertEqual(TileVariantRules.barFraction(78), 0.78, accuracy: 0.0001)
        XCTAssertEqual(TileVariantRules.barFraction(nil), 0)
        XCTAssertEqual(TileVariantRules.barFraction(140), 1)
        XCTAssertEqual(TileVariantRules.average([60, nil, 80]), 70)
        XCTAssertNil(TileVariantRules.average([nil, nil]))
    }

    func testWeekPlanColumnHeightsOrderTrainingAboveRest() {
        XCTAssertGreaterThan(WeekPlanColumns.height(.train(hard: true)), WeekPlanColumns.height(.train(hard: false)))
        XCTAssertGreaterThan(WeekPlanColumns.height(.train(hard: false)), WeekPlanColumns.height(.rest))
    }
}
