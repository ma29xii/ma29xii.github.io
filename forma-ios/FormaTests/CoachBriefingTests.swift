import XCTest
@testable import Forma

final class CoachBriefingTests: XCTestCase {
    private func input(_ edit: (inout CoachBriefing.Input) -> Void = { _ in }) -> CoachBriefing.Input {
        var i = CoachBriefing.Input(weekday: 2)
        edit(&i)
        return i
    }

    func testAlwaysThreeSentences() {
        XCTAssertEqual(CoachBriefing.sentences(input()).count, 3)
        XCTAssertEqual(CoachBriefing.sentences(input { $0.recovery = 80; $0.facts = ["Ich meide Koffein nach 14 Uhr"] }).count, 3)
    }

    func testRecoveryUsesMeasuredNumberOnly() {
        XCTAssertTrue(CoachBriefing.recoverySentence(input { $0.recovery = 72 }).contains("72 von 100"))
        let none = CoachBriefing.recoverySentence(input())
        XCTAssertFalse(none.contains("von 100"))
        XCTAssertTrue(none.contains("synchronisiert"))
    }

    func testForecastOnlyWithoutMeasurement() {
        let forecast = CoachBriefing.recoverySentence(input { $0.forecast = "Morgen eher um 60 (Schätzung)" })
        XCTAssertTrue(forecast.contains("Schätzung"))
        XCTAssertTrue(CoachBriefing.recoverySentence(input { $0.recovery = 50; $0.forecast = "Prognose" }).contains("50 von 100"))
    }

    func testPlanFollowsRecoveryAndHabits() {
        XCTAssertTrue(CoachBriefing.planSentence(input { $0.trainedToday = true }).contains("schon trainiert"))
        XCTAssertTrue(CoachBriefing.planSentence(input { $0.recovery = 20; $0.preferredWeekdays = [2] }).contains("locker"))
        XCTAssertTrue(CoachBriefing.planSentence(input { $0.preferredWeekdays = [2]; $0.routine = "Push" }).contains("Push"))
        XCTAssertTrue(CoachBriefing.planSentence(input { $0.preferredWeekdays = [4] }).contains("kein fester"))
    }

    func testTipRotatesAndFallsBack() {
        let facts = ["A", "B"]
        let a = CoachBriefing.tipSentence(input { $0.facts = facts; $0.dayNumber = 0 })
        let b = CoachBriefing.tipSentence(input { $0.facts = facts; $0.dayNumber = 1 })
        XCTAssertNotEqual(a, b)
        XCTAssertTrue(CoachBriefing.tipSentence(input { $0.learnedLines = ["Schlaf im Schnitt 7 h"] }).contains("Mir ist aufgefallen"))
        XCTAssertTrue(CoachBriefing.tipSentence(input()).contains("lerne"))
    }

    func testNextFireUsesWakeTimeAndFreeDays() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        // Freitag 2026-12-04, 23:00 → Samstag mit freier Weckzeit 9:00 (+5 min)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 23))!
        let fire = CoachBriefing.nextFire(now: now, workdayWake: 6 * 60 + 30, freeDayWake: 9 * 60, calendar: cal)!
        let c = cal.dateComponents([.day, .hour, .minute], from: fire)
        XCTAssertEqual(c.day, 5)
        XCTAssertEqual(c.hour, 9)
        XCTAssertEqual(c.minute, 5)
        // Montag früh vor der Weckzeit → am selben Tag
        let early = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 5))!
        let same = CoachBriefing.nextFire(now: early, workdayWake: 6 * 60 + 30, freeDayWake: 9 * 60, calendar: cal)!
        XCTAssertEqual(cal.component(.day, from: same), 7)
        XCTAssertEqual(cal.component(.minute, from: same), 35)
    }
}
