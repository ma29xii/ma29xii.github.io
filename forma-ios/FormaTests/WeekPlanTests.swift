import XCTest
@testable import Forma

final class WeekPlanTests: XCTestCase {
    private let calendar = Calendar.forma
    private var monday: Date { WeekPlanner.weekStart(for: Date(timeIntervalSince1970: 1_800_000_000), calendar: calendar) }

    private func input(recovery: Int? = 70, debt: Double = 0, history: Int = 30, busy: [Double]? = nil, sessions: Int = 3) -> WeekPlanner.Input {
        .init(weekStart: monday, recovery: recovery, sleepDebtHours: debt, historyDays: history, busyMinutes: busy, sessionsPerWeek: sessions)
    }

    func testWeekStartIsAMonday() {
        XCTAssertEqual(calendar.component(.weekday, from: monday), 2)
    }

    func testNoTwoTrainingDaysNextToEachOther() {
        for sessions in 1...6 {
            let days = WeekPlanner.plan(input(sessions: sessions)).days
            let trainIndices = days.indices.filter { if case .train = days[$0].kind { true } else { false } }
            XCTAssertTrue(zip(trainIndices, trainIndices.dropFirst()).allSatisfy { $1 - $0 >= 2 }, "sessions \(sessions)")
            XCTAssertTrue((2...4).contains(trainIndices.count))
        }
    }

    func testBusyDaysAreAvoided() {
        let busy: [Double] = [600, 0, 600, 0, 600, 0, 0]
        let days = WeekPlanner.plan(input(busy: busy)).days
        XCTAssertEqual(days[0].kind, .rest)
        XCTAssertEqual(days[2].kind, .rest)
        XCTAssertEqual(days[4].kind, .rest)
    }

    func testTiredWeekHasOneHardDayAndEarlierBed() {
        let plan = WeekPlanner.plan(input(debt: 4))
        let hard = plan.days.filter { $0.kind == .train(hard: true) }
        XCTAssertEqual(hard.count, 1)
        XCTAssertTrue(plan.days.allSatisfy { $0.bedtimeEarlierMinutes == 30 })
    }

    func testQualityIsHonest() {
        XCTAssertEqual(WeekPlanner.plan(input(busy: nil)).quality, .basis, "Ohne Kalender nur Basis")
        XCTAssertEqual(WeekPlanner.plan(input(history: 5, busy: Array(repeating: 0, count: 7))).quality, .basis)
        XCTAssertEqual(WeekPlanner.plan(input(recovery: nil, busy: Array(repeating: 0, count: 7))).quality, .basis)
        XCTAssertEqual(WeekPlanner.plan(input(busy: Array(repeating: 0, count: 7))).quality, .genau)
    }

    func testBadNightMovesHardSession() {
        let plan = WeekPlanner.plan(input())
        guard let index = plan.days.firstIndex(where: { $0.kind == .train(hard: true) }) else { return XCTFail("kein hartes Training") }
        let moved = WeekPlanner.moveIfBadNight(plan, today: plan.days[index].date, recovery: 20, calendar: calendar)
        XCTAssertEqual(moved.days[index].kind, .train(hard: false))
        let before = plan.days.filter { $0.kind == .train(hard: true) }.count
        XCTAssertLessThanOrEqual(moved.days.filter { $0.kind == .train(hard: true) }.count, before)
        XCTAssertEqual(WeekPlanner.moveIfBadNight(plan, today: plan.days[index].date, recovery: 80, calendar: calendar), plan)
    }
}

final class WeekPlanTextTests: XCTestCase {
    func testRecognizesWeekPlanQuestions() {
        XCTAssertTrue(WeekPlanText.isRequest("Plane meine Woche"))
        XCTAssertTrue(WeekPlanText.isRequest("Wie sieht mein Wochenplan aus?"))
        XCTAssertFalse(WeekPlanText.isRequest("Wie war meine Erholung?"))
        XCTAssertFalse(WeekPlanText.isRequest("Wie war die Woche beim Schlaf?"))
    }
}

final class DayReviewTests: XCTestCase {
    func testRecognizesReviewQuestions() {
        XCTAssertTrue(DayReview.isRequest("Wie war mein Tag?"))
        XCTAssertTrue(DayReview.isRequest("Mach einen Rückblick"))
        XCTAssertFalse(DayReview.isRequest("Wie war mein Schlaf?"))
    }
}
