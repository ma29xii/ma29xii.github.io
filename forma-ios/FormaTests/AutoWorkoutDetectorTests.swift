import XCTest
@testable import Forma

final class AutoWorkoutDetectorTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { base.addingTimeInterval(24 * 3600) }

    private func hour(_ offset: Int, hr: Double? = nil, energy: Double? = nil, steps: Double? = nil) -> HourlyMetrics {
        let start = base.addingTimeInterval(Double(offset) * 3600)
        return HourlyMetrics(start: start, end: start.addingTimeInterval(3600), steps: steps, activeEnergy: energy, heartRate: hr)
    }

    func testQuietSessionWithRaisedPulseIsDetected() throws {
        let found = AutoWorkoutDetector.detect(hours: [hour(3, hr: 90, energy: 140, steps: 300)], restingHR: 58, workouts: [], now: now)
        let candidate = try XCTUnwrap(found.first)
        XCTAssertTrue(candidate.isQuiet)
        XCTAssertEqual(candidate.duration, 3600)
    }

    func testWalkingAloneIsNotEnough() {
        let found = AutoWorkoutDetector.detect(hours: [hour(3, hr: 80, energy: 90, steps: 4_000)], restingHR: 58, workouts: [], now: now)
        XCTAssertTrue(found.isEmpty)
    }

    func testConsecutiveHoursMergeAndKnownWorkoutsHide() {
        let hours = [hour(3, hr: 120, energy: 300, steps: 4_000), hour(4, hr: 125, energy: 320, steps: 5_000)]
        XCTAssertEqual(AutoWorkoutDetector.detect(hours: hours, restingHR: 58, workouts: [], now: now).first?.duration, 7200)
        let known = WorkoutSummary(name: "Lauf", start: base.addingTimeInterval(3 * 3600 + 600), duration: 1800, energy: nil)
        XCTAssertTrue(AutoWorkoutDetector.detect(hours: hours, restingHR: 58, workouts: [known], now: now).isEmpty)
    }

    func testDismissedAndUnfinishedHoursAreSkipped() {
        let hours = [hour(3, hr: 120, energy: 300)]
        XCTAssertTrue(AutoWorkoutDetector.detect(hours: hours, restingHR: 58, workouts: [], dismissed: [hours[0].start], now: now).isEmpty)
        XCTAssertTrue(AutoWorkoutDetector.detect(hours: hours, restingHR: 58, workouts: [], now: base).isEmpty)   // Stunde noch nicht zu Ende
    }

    func testStoreRoundTrip() throws {
        let suite = "forma.test.autoworkout.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let candidate = try XCTUnwrap(AutoWorkoutDetector.detect(hours: [hour(3, hr: 120, energy: 300)], restingHR: 58, workouts: [], now: now).first)
        AutoWorkoutStore.confirm(candidate, in: defaults, now: now)
        AutoWorkoutStore.confirm(candidate, in: defaults, now: now)   // doppelt bestätigen ändert nichts
        XCTAssertEqual(AutoWorkoutStore.confirmed(in: defaults).count, 1)
        AutoWorkoutStore.dismiss(candidate, in: defaults, now: now)
        XCTAssertEqual(AutoWorkoutStore.dismissed(in: defaults), [candidate.start])
    }
}
