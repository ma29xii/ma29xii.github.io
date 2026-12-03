import XCTest
@testable import Forma

final class FiniteIntTests: XCTestCase {
    func testRoundsNormalValues() {
        XCTAssertEqual(Int(finite: 41.6), 42)
        XCTAssertEqual(Int(finite: -0.4), 0)
    }

    func testNonFiniteGivesFallback() {
        XCTAssertEqual(Int(finite: .nan), 0)
        XCTAssertEqual(Int(finite: .infinity, fallback: 7), 7)
        XCTAssertEqual(Int(finite: 1e300, fallback: -1), -1)
    }
}
