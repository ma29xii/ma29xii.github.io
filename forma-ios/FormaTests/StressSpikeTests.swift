import XCTest
@testable import Forma

final class StressSpikeTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// Slots von je 15 Minuten, der letzte endet `endedAgo` Sekunden vor `now`.
    private func slots(_ values: [Double?], endedAgo: TimeInterval = 0) -> [StressSlot] {
        let end = now.addingTimeInterval(-endedAgo)
        return values.enumerated().map { index, value in
            let offset = Double(values.count - index) * 900
            return StressSlot(start: end.addingTimeInterval(-offset), end: end.addingTimeInterval(-offset + 900), value: value)
        }
    }

    func testTwoHighSlotsInARowAreASpike() {
        XCTAssertTrue(StressSpike.detect(slots: slots([0.5, 2.4, 2.6]), now: now, lastNotified: nil))
    }

    func testSingleHighSlotOrLowEndIsNoSpike() {
        XCTAssertFalse(StressSpike.detect(slots: slots([0.5, 0.6, 2.6]), now: now, lastNotified: nil))
        XCTAssertFalse(StressSpike.detect(slots: slots([2.5, 2.6, 0.8]), now: now, lastNotified: nil))
        XCTAssertFalse(StressSpike.detect(slots: [], now: now, lastNotified: nil))
    }

    func testGapOrMissingValueBreaksTheBlock() {
        XCTAssertFalse(StressSpike.detect(slots: slots([2.5, nil, 2.6]), now: now, lastNotified: nil))
    }

    func testOldSpikeIsOver() {
        XCTAssertFalse(StressSpike.detect(slots: slots([2.5, 2.6, 2.7], endedAgo: 3 * 3600), now: now, lastNotified: nil))
    }

    func testCooldownAfterLastNotification() {
        let high = slots([2.5, 2.6, 2.7])
        XCTAssertFalse(StressSpike.detect(slots: high, now: now, lastNotified: now.addingTimeInterval(-30 * 60)))
        XCTAssertTrue(StressSpike.detect(slots: high, now: now, lastNotified: now.addingTimeInterval(-2 * 3600)))
    }
}
