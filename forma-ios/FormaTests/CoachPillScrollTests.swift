import XCTest
@testable import Forma

final class CoachPillScrollTests: XCTestCase {
    func testHiddenAtTopAndShownWhenScrolledDown() {
        XCTAssertTrue(CoachPillScroll.isHidden(offset: 0))
        XCTAssertTrue(CoachPillScroll.isHidden(offset: -20), "Überziehen oben bleibt versteckt")
        XCTAssertFalse(CoachPillScroll.isHidden(offset: CoachPillScroll.revealOffset))
        XCTAssertFalse(CoachPillScroll.isHidden(offset: 400))
    }
}

final class PillPlusRulesTests: XCTestCase {
    func testAlwaysBetweenFourAndSixWithoutDuplicates() {
        for hour in 0..<24 {
            for trained in [false, true] {
                let list = PillPlusRules.actions(for: .init(hour: hour, trainedToday: trained))
                XCTAssertTrue((4...6).contains(list.count), "hour \(hour)")
                XCTAssertEqual(Set(list).count, list.count)
            }
        }
    }

    func testMorningStartsWithWeightThenMeal() {
        XCTAssertEqual(Array(PillPlusRules.actions(for: .init(hour: 7)).prefix(2)), [.weight, .track])
    }

    func testEveningOffersSleepPlan() {
        XCTAssertTrue(PillPlusRules.actions(for: .init(hour: 21, hasWeight: true, hasMeal: true)).prefix(2).contains(.sleepPlan))
    }
}

final class DockMetricsTests: XCTestCase {
    func testPillAndPlusAreEquallyTallAndDockIsNarrow() {
        XCTAssertEqual(DockMetrics.plusSize, DockMetrics.pillHeight)
        XCTAssertGreaterThanOrEqual(DockMetrics.tabWidth, 44)
        XCTAssertGreaterThanOrEqual(DockMetrics.pillHeight + DockMetrics.tabHeight, 0)
        // Schmale Kapsel in der Mitte, nicht Rand zu Rand: deutlich unter der iPhone-Breite von 393 pt.
        XCTAssertLessThan(DockMetrics.rowWidth(tabs: 3), 200)
        XCTAssertEqual(DockMetrics.rowWidth(tabs: 3), 180)
    }
}
