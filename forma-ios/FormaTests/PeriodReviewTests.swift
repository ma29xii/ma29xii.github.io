import XCTest
@testable import Forma

final class PeriodReviewTests: XCTestCase {
    private let cal = Calendar.forma
    private let now = Calendar.forma.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 12))!

    private func day(_ offset: Int, sleep: TimeInterval? = nil, trained: Bool = false,
                     kcal: Double? = nil, weight: Double? = nil) -> PeriodReview.Day {
        let date = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now))!
        return .init(date: date, sleep: sleep, trained: trained, kcal: kcal, weightKg: weight)
    }

    func testRequestDetection() {
        XCTAssertEqual(PeriodReview.request("Wochenrückblick bitte"), .week)
        XCTAssertEqual(PeriodReview.request("Wie war meine Woche?"), .week)
        XCTAssertEqual(PeriodReview.request("Mein Wrapped"), .year)
        XCTAssertEqual(PeriodReview.request("Monatsrückblick"), .month)
        XCTAssertNil(PeriodReview.request("Plane meine Woche"))
        XCTAssertNil(PeriodReview.request("Wie viel Protein?"))
    }

    func testMenuQuestionsAreRecognisedAsTheirOwnSpan() {
        for span in PeriodReview.Span.allCases { XCTAssertEqual(PeriodReview.request(span.question), span) }
    }

    func testSummaryAveragesOnlyMeasuredDays() {
        let days = [day(0, sleep: 7 * 3600, trained: true, kcal: 2000, weight: 80),
                    day(1, sleep: 8 * 3600, trained: true, kcal: 2200),
                    day(2),
                    day(3, trained: true, weight: 79)]
        let s = PeriodReview.summary(.week, days: days, now: now)
        XCTAssertEqual(s.nights, 2)
        XCTAssertEqual(s.averageSleep, 7.5 * 3600)
        XCTAssertEqual(s.trainingDays, 3)
        XCTAssertEqual(s.foodDays, 2)
        XCTAssertEqual(s.averageKcal, 2100)
        XCTAssertEqual(s.weightChange ?? 0, 1, accuracy: 0.001)
    }

    func testDaysOutsideTheSpanAreIgnoredAndStreakCounts() {
        let days = [day(10, trained: true), day(2, trained: true), day(1, trained: true), day(0)]
        let s = PeriodReview.summary(.week, days: days, now: now)
        XCTAssertEqual(s.trainingDays, 2)
        XCTAssertEqual(s.longestStreak, 2)
    }

    func testSingleWeightGivesNoChange() {
        let s = PeriodReview.summary(.week, days: [day(0, weight: 80)], now: now)
        XCTAssertNil(s.weightChange)
    }

    func testEmptyDataSaysSoInsteadOfInventingNumbers() {
        let s = PeriodReview.summary(.month, days: [], now: now)
        XCTAssertTrue(s.isEmpty)
        XCTAssertTrue(PeriodReview.lines(s).isEmpty)
        XCTAssertTrue(PeriodReview.answer(s).contains("noch keine Daten"))
    }

    func testYearFindsBestMonth() {
        let days = (0..<3).map { day($0, trained: true) } + [day(40, trained: true)]
        let s = PeriodReview.summary(.year, days: days, now: now)
        XCTAssertEqual(s.bestMonth, 12)
    }
}

final class CoachAssistTests: XCTestCase {
    func testClarifyAsksOnlyWhenTargetIsMissing() {
        XCTAssertNotNil(CoachClarify.question(for: "Trag das bitte ein"))
        XCTAssertNotNil(CoachClarify.question(for: "speichern"))
        XCTAssertNil(CoachClarify.question(for: "Trag 500 ml Wasser ein"))
        XCTAssertNil(CoachClarify.question(for: "Wie schlafe ich besser?"))
    }

    func testDeleteRequestFindsTarget() {
        XCTAssertEqual(CoachDelete.request("Lösch meinen letzten Eintrag zum Wasser").target, .water)
        XCTAssertEqual(CoachDelete.request("Lösche das letzte Essen").target, .food)
        XCTAssertEqual(CoachDelete.request("Lösch mein letztes Gewicht").target, .weight)
        XCTAssertTrue(CoachDelete.request("Lösch den letzten Eintrag").isDelete)
        XCTAssertNil(CoachDelete.request("Lösch den letzten Eintrag").target)
        XCTAssertFalse(CoachDelete.request("Wie viel Wasser habe ich getrunken?").isDelete)
    }

    func testQuietLevels() {
        XCTAssertTrue(CoachQuiet.shows(priority: 0, .normal))
        XCTAssertFalse(CoachQuiet.shows(priority: 0, .few))
        XCTAssertTrue(CoachQuiet.shows(priority: 1, .few))
        XCTAssertFalse(CoachQuiet.shows(priority: 1, .off))
    }

    func testInstructionsAreRemembered() {
        let found = CoachMemory.extractFacts(from: "Ab jetzt antworte bitte kürzer.")
        XCTAssertEqual(found.facts, ["Ab jetzt antworte bitte kürzer"])
        XCTAssertFalse(found.explicit)
    }
}
