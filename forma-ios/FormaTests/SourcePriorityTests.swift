import XCTest
@testable import Forma

final class SourcePriorityTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)
    private var day: Date { calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000)) }

    func testGoogleFirstIsDefault() {
        let google = [DayMetrics(date: day, restingHR: 52)]
        let apple = [DayMetrics(date: day, restingHR: 60)]
        XCTAssertEqual(HealthKitOverlay.fill(google, with: apple)[0].restingHR, 52)
    }

    func testAppleFirstPerGroupOnly() {
        let google = [DayMetrics(date: day, restingHR: 52, steps: 1000)]
        let apple = [DayMetrics(date: day, restingHR: 60, steps: 9000)]
        let merged = HealthKitOverlay.fill(google, with: apple, appleFirst: [.heart])[0]
        XCTAssertEqual(merged.restingHR, 60)
        XCTAssertEqual(merged.steps, 1000)
    }

    func testAppleFirstFallsBackToGoogleWhenAppleMissing() {
        let google = [DayMetrics(date: day, restingHR: 52)]
        let apple = [DayMetrics(date: day, steps: 5)]
        XCTAssertEqual(HealthKitOverlay.fill(google, with: apple, appleFirst: [.heart])[0].restingHR, 52)
    }

    func testSameSessionFromTwoSourcesCountsOnce() {
        let start = day.addingTimeInterval(18 * 3600)
        // Hevy über Apple Health (Krafttraining) und dieselbe Einheit bei Google (andere Art, 2 Minuten versetzt)
        let apple = WorkoutSummary(name: "Krafttraining", start: start, duration: 3600, energy: nil, isStrength: true)
        let google = WorkoutSummary(name: "Training", start: start.addingTimeInterval(120), duration: 3540, energy: 300)
        XCTAssertEqual(HealthKitOverlay.mergedWorkouts([google], [apple], appleFirst: false).count, 1)
        XCTAssertEqual(HealthKitOverlay.mergedWorkouts([google], [apple], appleFirst: true).first?.name, "Krafttraining")
    }

    func testDifferentSessionsAreBothKept() {
        let a = WorkoutSummary(name: "Training", start: day.addingTimeInterval(7 * 3600), duration: 1800, energy: nil)
        let b = WorkoutSummary(name: "Krafttraining", start: day.addingTimeInterval(18 * 3600), duration: 3600, energy: nil,
                               isStrength: true)
        XCTAssertEqual(HealthKitOverlay.mergedWorkouts([a], [b], appleFirst: false).count, 2)
    }

    func testPriorityRoundTrip() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SourcePriorityTests-\(UUID().uuidString)"))
        XCTAssertTrue(SourcePriority.load(defaults).isEmpty)
        SourcePriority.save([.sleep, .heart], defaults)
        XCTAssertEqual(SourcePriority.load(defaults), [.sleep, .heart])
    }
}
