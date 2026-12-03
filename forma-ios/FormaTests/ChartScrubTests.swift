import XCTest
@testable import Forma

final class ChartScrubTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

    func testNearestPicksClosestPoint() {
        let dates = [at(0), at(60), at(120)]
        XCTAssertEqual(ChartScrubRules.nearest(to: at(70), in: dates, at: { $0 }), at(60))
    }

    func testNearestTooFarIsNil() {
        let dates = [at(0), at(120)]
        XCTAssertNil(ChartScrubRules.nearest(to: at(60), in: dates, maxDistance: 35 * 60, at: { $0 }))
    }

    func testNearestEmptyIsNil() {
        XCTAssertNil(ChartScrubRules.nearest(to: at(0), in: [Date](), at: { $0 }))
    }

    func testSegmentSelection() {
        let segments = [ChartScrubSegment(start: at(0), end: at(30), title: "Kern"),
                        ChartScrubSegment(start: at(30), end: at(90), title: "Tief")]
        XCTAssertEqual(ChartScrubRules.segment(at: at(30), in: segments)?.title, "Tief")
        XCTAssertEqual(ChartScrubRules.segment(at: at(10), in: segments)?.title, "Kern")
        XCTAssertEqual(ChartScrubRules.segment(at: at(90), in: segments)?.title, "Tief")
        XCTAssertNil(ChartScrubRules.segment(at: at(200), in: segments))
        XCTAssertNil(ChartScrubRules.segment(at: at(0), in: []))
    }

    func testSegmentLabelHasDuration() {
        let segment = ChartScrubSegment(start: at(0), end: at(75), title: "Tief")
        XCTAssertTrue(ChartScrubRules.segmentLabel(segment).hasPrefix("Tief · 1 h 15 min · "))
    }
}
