import XCTest
@testable import Forma

final class SleepRequirementTests: XCTestCase {
    func testAgeRanges() {
        XCTAssertEqual(SleepRequirement.range(age: 30), 7...9)
        XCTAssertEqual(SleepRequirement.range(age: 16), 8...10)
        XCTAssertEqual(SleepRequirement.range(age: 70), 7...8)
        XCTAssertEqual(SleepRequirement.range(age: nil), 7...9)
        XCTAssertEqual(SleepRequirement.range(age: .nan), 7...9)
    }

    func testBaseNeedIsMiddleOfRange() {
        XCTAssertEqual(SleepRequirement.baseNeed(age: 30), 8 * 3600)
        XCTAssertEqual(SleepRequirement.baseNeed(age: 70), 7.5 * 3600)
        XCTAssertEqual(SleepRequirement.rangeText(age: 30), "7–9 h")
    }

    func testPlannerUsesAgeOnlyWithoutMeasurement() {
        let plan = SleepPlanner()
        XCTAssertEqual(plan.need(measured: nil, age: 70).duration, 7.5 * 3600)
        XCTAssertEqual(plan.need(measured: nil, age: 70).tier, .estimated)
        XCTAssertEqual(plan.need(measured: 8.5 * 3600, age: 70).duration, 8.5 * 3600)
    }

    func testComfortWindowAndCycles() {
        let bed = Date(timeIntervalSince1970: 1_800_000_000)
        let window = SleepRequirement.comfortWindow(bed: bed)
        XCTAssertEqual(window.upperBound.timeIntervalSince(window.lowerBound), 30 * 60)
        let wake = bed.addingTimeInterval(8 * 3600)
        let cycles = SleepRequirement.cycleBedtimes(wake: wake)
        XCTAssertEqual(cycles.map(\.cycles), [4, 5, 6])
        // 5 Zyklen = 475 min + 15 min Einschlafen vor der Weckzeit.
        let mid = cycles[1].window.lowerBound.addingTimeInterval(SleepRequirement.comfortMargin)
        XCTAssertEqual(wake.timeIntervalSince(mid), 490 * 60, accuracy: 0.5)
    }
}
