import XCTest
@testable import Forma

final class SleepScoreBreakdownTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func night(asleep hours: Double, inBed: Double, deepRem: Double? = nil) -> SleepNight {
        let end = start.addingTimeInterval(inBed * 3600)
        guard let deepRem else {
            return SleepNight(start: start, end: end, segments: [], reportedAsleep: hours * 3600)
        }
        let rest = hours - deepRem
        let mid = start.addingTimeInterval(deepRem * 3600)
        return SleepNight(start: start, end: end, segments: [
            .init(stage: .deep, start: start, end: mid),
            .init(stage: .core, start: mid, end: mid.addingTimeInterval(rest * 3600))
        ])
    }

    func testPartsAddUpToTheScore() throws {
        for night in [night(asleep: 7.5, inBed: 8, deepRem: 2), night(asleep: 6, inBed: 8), night(asleep: 9, inBed: 9.2, deepRem: 3.5)] {
            let breakdown = try XCTUnwrap(SleepScoreBreakdown.make(night, need: 7.75 * 3600))
            XCTAssertEqual(breakdown.total, ScoreEngine.sleepScore(night, need: 7.75 * 3600))
            XCTAssertLessThanOrEqual(breakdown.parts.map(\.points).reduce(0, +), 100.0001)
        }
    }

    func testWithoutStagesThereIsNoRestorativePart() throws {
        let breakdown = try XCTUnwrap(SleepScoreBreakdown.make(night(asleep: 7.75, inBed: 8), need: 7.75 * 3600))
        XCTAssertNil(breakdown.restorative)
        XCTAssertEqual(breakdown.parts.count, 2)
        XCTAssertEqual(breakdown.duration.fraction, 1, accuracy: 0.0001)
    }

    func testNoSleepGivesNoBreakdown() {
        XCTAssertNil(SleepScoreBreakdown.make(SleepNight(start: start, end: start, segments: []), need: 7.75 * 3600))
        XCTAssertEqual(ScoreEngine.sleepScore(nil, need: 7.75 * 3600), 0)
    }
}
