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
        // Alle Elemente gleich hoch: Tab-Kapsel (Tab + Rand) = Pille = „+“.
        XCTAssertEqual(DockMetrics.tabHeight + DockMetrics.inset * 2, DockMetrics.pillHeight)
        // Vier Tabs: schmale Kapsel in der Mitte, nicht Rand zu Rand (iPhone-Breite 393 pt).
        XCTAssertEqual(FormaDock.tabs.count, 4)
        XCTAssertEqual(DockMetrics.rowWidth(tabs: 4), 4 * 48 + 4 + 8 + 44)
        XCTAssertLessThan(DockMetrics.rowWidth(tabs: 4), 300)
    }

    func testScrubbingPicksTabUnderFingerAndClamps() {
        XCTAssertEqual(DockMetrics.tabIndex(atX: -50, count: 4), 0)
        XCTAssertEqual(DockMetrics.tabIndex(atX: DockMetrics.inset + 1, count: 4), 0)
        XCTAssertEqual(DockMetrics.tabIndex(atX: DockMetrics.inset + DockMetrics.tabWidth + 1, count: 4), 1)
        XCTAssertEqual(DockMetrics.tabIndex(atX: DockMetrics.inset + DockMetrics.tabWidth * 3 + 1, count: 4), 3)
        XCTAssertEqual(DockMetrics.tabIndex(atX: 9999, count: 4), 3)
    }

    func testDockHeightCountsPillOnlyWhenVisible() {
        XCTAssertEqual(DockMetrics.dockHeight(pillVisible: false), DockMetrics.pillHeight + DockMetrics.bottomPadding)
        XCTAssertEqual(DockMetrics.dockHeight(pillVisible: true) - DockMetrics.dockHeight(pillVisible: false),
                       DockMetrics.pillHeight + DockMetrics.gap)
    }

    func testTrainingTabSitsNextToHealth() {
        let order = FormaDock.tabs.map(\.tab)
        XCTAssertEqual(order, [.today, .food, .training, .health])
    }
}
