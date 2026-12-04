import XCTest
@testable import Forma

final class SleepWithoutScoreTests: XCTestCase {
    private func firstNight() -> DashboardDay {
        let day = Date.now.startOfDay
        let night = SleepNight(start: day.addingTimeInterval(-3600), end: day.addingTimeInterval(7 * 3600),
                               segments: [], reportedAsleep: 8 * 3600)
        return DashboardDay(day: DayMetrics(date: day, sleep: night), history: [])
    }

    func testDurationAndReasonAppearWhenScoreIsMissing() {
        let snapshot = firstNight()
        XCTAssertNil(snapshot.sleepScore)
        XCTAssertEqual(snapshot.sleepDurationWithoutScore, 8 * 3600)
        let spoken = snapshot.spokenValue(for: .sleep)
        XCTAssertTrue(spoken.contains(Format.duration(8 * 3600)))
        XCTAssertTrue(spoken.contains(DashboardDay.sleepScoreReason))
    }

    func testNoSleepKeepsPlainNoMeasurement() {
        let snapshot = DashboardDay(day: DayMetrics(date: Date.now.startOfDay), history: [])
        XCTAssertNil(snapshot.sleepDurationWithoutScore)
        XCTAssertEqual(snapshot.spokenValue(for: .sleep), DashboardRing.spokenValue(kind: .sleep, value: nil))
    }
}
