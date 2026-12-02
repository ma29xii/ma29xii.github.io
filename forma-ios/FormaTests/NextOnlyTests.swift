import XCTest
@testable import Forma

final class NextOnlyTests: XCTestCase {
    func testPicksTheMostImportantActionOnly() {
        let morning = NextActionRules.Day(hour: 8)
        XCTAssertEqual(NextOnlyRules.action(for: morning), .weight)
        let done = NextActionRules.Day(hour: 8, hasWeight: true, hasMeal: true, waterMilliliters: 2000)
        XCTAssertNil(NextOnlyRules.action(for: done), "Nichts zu tun: keine Karte")
    }

    func testDurations() {
        XCTAssertEqual(NextOnlyRules.minutes(for: .water), 2)
        XCTAssertEqual(NextOnlyRules.minutes(for: .breathe), 3)
    }

    func testBedtimeBandOnlyInLastThreeHours() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func band(_ minutes: Double?) -> String? {
            NextOnlyRules.bedtimeBand(now: now, bedtime: minutes.map { now.addingTimeInterval($0 * 60 + 5) })
        }
        XCTAssertEqual(band(40), "Noch 40 Min bis Bettzeit")
        XCTAssertEqual(band(120), "Noch 2 h bis Bettzeit")
        XCTAssertEqual(band(95), "Noch 1 h 35 Min bis Bettzeit")
        XCTAssertNil(band(300))
        XCTAssertNil(band(-10), "Nach der Bettzeit kein Band")
        XCTAssertNil(band(nil))
    }

    func testRewardNeverScolds() {
        XCTAssertEqual(NextOnlyRules.reward(streakDays: 0), "Erledigt. Gut gemacht.")
        XCTAssertTrue(NextOnlyRules.reward(streakDays: 5).contains("5 Tage"))
        XCTAssertFalse(NextOnlyRules.reward(streakDays: 0).lowercased().contains("verloren"))
    }
}
