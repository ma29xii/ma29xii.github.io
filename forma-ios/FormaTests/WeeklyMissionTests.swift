import XCTest
@testable import Forma

final class WeeklyMissionTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    private func day(_ number: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: number))!
    }

    func testKindRotatesWithTheWeek() {
        let first = WeeklyMission.kind(forWeekOf: day(16), calendar: calendar)
        let next = WeeklyMission.kind(forWeekOf: day(23), calendar: calendar)
        XCTAssertNotEqual(first, next)
        XCTAssertEqual(first, WeeklyMission.kind(forWeekOf: day(20), calendar: calendar), "gleiche Woche, gleiche Aufgabe")
    }

    func testCountsOnlyDaysOfThisWeek() {
        let now = day(20)
        let kind = WeeklyMission.kind(forWeekOf: now, calendar: calendar)
        func metrics(_ number: Int) -> DayMetrics {
            switch kind {
            case .steps: DayMetrics(date: day(number), steps: 9_000)
            case .sleep: DayMetrics(date: day(number), sleep: SleepNight(start: day(number), end: day(number).addingTimeInterval(8 * 3600), segments: [], reportedAsleep: 8 * 3600))
            case .training: DayMetrics(date: day(number), workouts: [WorkoutSummary(name: "Lauf", start: day(number), duration: 3600, energy: nil)])
            }
        }
        let mission = WeeklyMission.make(now: now, days: [metrics(15), metrics(16), metrics(18), metrics(21)], calendar: calendar)
        XCTAssertEqual(mission.done, 2, "Sonntag davor und Tage nach heute zählen nicht")
        XCTAssertFalse(mission.isComplete)
    }

    func testPausedDaysLowerTheTargetButNeverBelowOne() {
        let now = day(20)
        let paused: Set<Date> = [day(16), day(17), day(18), day(19), day(20), day(21), day(22)]
        let mission = WeeklyMission.make(now: now, days: [], pausedDays: paused, calendar: calendar)
        XCTAssertEqual(mission.target, 1)
        XCTAssertEqual(mission.fraction, 0)
    }

    func testProgressText() {
        XCTAssertEqual(WeeklyMission(kind: .steps, target: 5, done: 2).progressText, "2 von 5")
        XCTAssertEqual(WeeklyMission(kind: .steps, target: 5, done: 5).progressText, "Geschafft")
        XCTAssertEqual(WeeklyMission(kind: .steps, target: 5, done: 9).fraction, 1)
    }
}
