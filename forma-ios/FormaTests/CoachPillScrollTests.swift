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
