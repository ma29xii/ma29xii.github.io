import XCTest
@testable import Forma

final class CoachVoiceTests: XCTestCase {
    private func voice(_ name: String, _ language: String = "de-DE", quality: Int = 0, male: Bool = false) -> CoachVoice.Candidate {
        .init(identifier: "id." + name, name: name, language: language, quality: quality, isMale: male)
    }

    func testOnlyMaleGermanVoicesAreChosen() {
        XCTAssertEqual(CoachVoice.pick(from: [voice("Anna", quality: 2), voice("Martin", male: true)])?.name, "Martin")
        XCTAssertNil(CoachVoice.pick(from: [voice("Anna", quality: 2)]))
    }

    func testPremiumBeatsEnhancedBeatsStandard() {
        let picked = CoachVoice.pick(from: [voice("Martin", male: true), voice("Yannick", quality: 1), voice("Markus", quality: 2)])
        XCTAssertEqual(picked?.name, "Markus")
        XCTAssertEqual(CoachVoice.pick(from: [voice("Martin", male: true), voice("Yannick", quality: 1)])?.name, "Yannick")
    }

    func testNoveltyVoicesAreNeverChosen() {
        let fun = [voice("Grandpa (Deutsch (Deutschland))", male: true), voice("Rocko", male: true), voice("Eddy", male: true)]
        XCTAssertNil(CoachVoice.pick(from: fun))
        XCTAssertEqual(CoachVoice.pick(from: fun + [voice("Martin", male: true)])?.name, "Martin")
    }

    func testKnownMaleNameCountsWhenSystemReportsNoGender() {
        XCTAssertEqual(CoachVoice.pick(from: [voice("Petra"), voice("Yannick (Erweitert)")])?.name, "Yannick (Erweitert)")
    }

    func testIgnoresNonGerman() {
        XCTAssertNil(CoachVoice.pick(from: [voice("Daniel", "en-GB", male: true)]))
    }

    func testPreferredIdentifierWins() {
        XCTAssertEqual(CoachVoice.pick(from: [voice("Anna"), voice("Markus", quality: 2, male: true)], preferred: "id.Anna")?.name, "Anna")
    }

    func testHintIsHonestWithoutGoodMaleVoice() {
        XCTAssertNotNil(CoachVoice.upgradeHint(candidates: [voice("Anna", quality: 2)]))
        XCTAssertTrue(CoachVoice.upgradeHint(candidates: [])?.contains("Systemstimme") == true)
        XCTAssertNotNil(CoachVoice.upgradeHint(candidates: [voice("Martin", male: true)]))
        XCTAssertNil(CoachVoice.upgradeHint(candidates: [voice("Markus", quality: 2, male: true)]))
    }
}
