import XCTest
@testable import Forma

final class RestDayAdviceTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    private func advice(recovery: Int? = 70, load: LoadTrend.Result? = nil, illness: IllnessAssessment.Level? = nil,
                        sick: Bool = false, streak: Int = 0) -> RestDayAdvice? {
        RestDayAdvice.make(recovery: recovery, load: load, illness: illness, sickMode: sick, trainingStreak: streak)
    }

    func testNothingSpeaksAgainstTraining() {
        XCTAssertNil(advice())
        XCTAssertNil(advice(recovery: 60, streak: 3))
    }

    func testLowRecoveryAlonePrefersActiveRecoveryButWithLoadItIsRest() {
        XCTAssertEqual(advice(recovery: 30)?.kind, .activeRecovery)
        XCTAssertEqual(advice(recovery: 30, load: .init(acute: 700, chronic: 400, ratio: 1.75))?.kind, .rest)
    }

    func testSickModeAndClearIllnessMeanRest() {
        XCTAssertEqual(advice(sick: true)?.kind, .rest)
        XCTAssertEqual(advice(illness: .clear)?.kind, .rest)
    }

    func testLongStreakWithMediumRecoverySuggestsEasyDay() {
        XCTAssertEqual(advice(recovery: 45, streak: 5)?.kind, .activeRecovery)
    }

    func testReasonsAreCapped() {
        XCTAssertLessThanOrEqual(advice(recovery: 20, load: .init(acute: 700, chronic: 400, ratio: 1.75), illness: .clear, sick: true, streak: 6)?.reasons.count ?? 0, 3)
    }

    func testTrainingStreakCountsBackAndSkipsEmptyToday() {
        let w = WorkoutSummary(name: "Lauf", start: today, duration: 1800, energy: nil)
        let days = (1...3).map { DayMetrics(date: today.adding(days: -$0), workouts: [w]) } + [DayMetrics(date: today)]
        XCTAssertEqual(RestDayAdvice.trainingStreak(days: days, endingAt: today), 3)
        XCTAssertEqual(RestDayAdvice.trainingStreak(days: [], endingAt: today), 0)
    }
}
