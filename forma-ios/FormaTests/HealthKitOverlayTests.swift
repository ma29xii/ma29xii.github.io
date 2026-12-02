import XCTest
@testable import Forma

final class HealthKitOverlayTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)
    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000)))!
    }

    func testOverlayFillsOnlyMissingValues() {
        let google = [DayMetrics(date: day(0), restingHR: 52, steps: nil)]
        let apple = [DayMetrics(date: day(0), restingHR: 60, steps: 4000), DayMetrics(date: day(1), steps: 100)]
        let merged = HealthKitOverlay.fill(google, with: apple)
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[0].restingHR, 52)
        XCTAssertEqual(merged[0].steps, 4000)
        XCTAssertEqual(merged[1].steps, 100)
    }

    func testNightsSplitOnLongGapAndKeepLongestPerDay() {
        let start = day(0).addingTimeInterval(22 * 3600)
        func segment(_ from: Double, _ hours: Double) -> SleepNight.Segment {
            .init(stage: .core, start: start.addingTimeInterval(from * 3600), end: start.addingTimeInterval((from + hours) * 3600))
        }
        // 22:00-04:00 Nacht, 10:00-10:30 Nickerchen am selben Tag
        let nights = HealthKitSource.nights(from: [segment(0, 6), segment(12, 0.5)], calendar: calendar)
        XCTAssertEqual(nights.count, 1)
        XCTAssertEqual(nights.values.first?.asleep, 6 * 3600)
    }
}
