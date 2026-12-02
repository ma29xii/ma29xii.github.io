import XCTest
@testable import Forma

final class BreathNudgeTests: XCTestCase {
    func testCooldownAllowsOneNudgePerHour() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(BreathNudge.mayNotify(now: now, last: nil))
        XCTAssertFalse(BreathNudge.mayNotify(now: now, last: now.addingTimeInterval(-600)))
        XCTAssertTrue(BreathNudge.mayNotify(now: now, last: now.addingTimeInterval(-BreathNudge.cooldown)))
    }
}
