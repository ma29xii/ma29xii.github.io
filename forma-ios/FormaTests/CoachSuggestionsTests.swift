import XCTest
@testable import Forma

final class CoachSuggestionsTests: XCTestCase {
    func testAlwaysThreeDistinctQuestions() {
        for hour in 0..<24 {
            let q = CoachSuggestions.questions(.init(hour: hour, forecastAvailable: hour % 2 == 0))
            XCTAssertEqual(q.count, 3, "Stunde \(hour)")
            XCTAssertEqual(Set(q).count, 3)
        }
    }

    func testMorningAsksAboutSleepAndEveningAboutBed() {
        XCTAssertEqual(CoachSuggestions.questions(.init(hour: 7)).first, "Wie war mein Schlaf?")
        XCTAssertTrue(CoachSuggestions.questions(.init(hour: 20)).contains("Wann soll ich ins Bett?"))
    }

    func testLowRecoveryChangesMorningQuestion() {
        let low = CoachSuggestions.questions(.init(hour: 8, recoveryAvailable: true, recovery: 20))
        XCTAssertTrue(low.contains("Wie erhole ich mich heute besser?"))
    }

    func testWithoutKeyOnlyLocallyAnswerableQuestions() {
        for hour in 0..<24 {
            for hasData in [true, false] {
                let q = CoachSuggestions.questions(.init(hour: hour, forecastAvailable: true, hasData: hasData, hasKey: false))
                XCTAssertEqual(q.count, 3, "Stunde \(hour)")
                XCTAssertTrue(q.allSatisfy(CoachSuggestions.isLocallyAnswerable), "Stunde \(hour): \(q)")
            }
        }
        XCTAssertFalse(CoachSuggestions.isLocallyAnswerable("Wie viel Eiweiß fehlt mir noch?"))
        XCTAssertFalse(CoachSuggestions.isLocallyAnswerable("Was kannst du für mich tun?"))
    }

    func testWithoutDataNoDataQuestions() {
        XCTAssertFalse(CoachSuggestions.questions(.init(hour: 8, hasData: false)).contains("Wie war mein Schlaf?"))
    }
}
