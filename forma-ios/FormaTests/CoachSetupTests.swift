import XCTest
@testable import Forma

final class CoachSetupTests: XCTestCase {
    func testStepFollowsWhatIsMissing() {
        XCTAssertEqual(CoachSetup.step(hasKey: true, isSample: false, hasData: true), .ready)
        XCTAssertEqual(CoachSetup.step(hasKey: false, isSample: false, hasData: true), .key)
        XCTAssertEqual(CoachSetup.step(hasKey: true, isSample: false, hasData: false), .data)
        XCTAssertEqual(CoachSetup.step(hasKey: false, isSample: false, hasData: false), .keyAndData)
    }

    func testSampleModeNeedsNothing() {
        XCTAssertEqual(CoachSetup.step(hasKey: false, isSample: true, hasData: false), .ready)
    }

    func testEveryMissingStepNamesOneNextAction() {
        XCTAssertNil(CoachSetup.hint(.ready))
        XCTAssertTrue(CoachSetup.hint(.key)?.contains("Schlüssel") == true)
        XCTAssertTrue(CoachSetup.hint(.data)?.contains("Verbinde ein Konto") == true)
        XCTAssertTrue(CoachSetup.hint(.keyAndData)?.contains("Erster Schritt") == true)
    }
}

final class MorningForecastTextTests: XCTestCase {
    func testRecognizesTomorrowQuestions() {
        XCTAssertTrue(MorningForecastText.isRequest("Wie erholt wache ich morgen auf?"))
        XCTAssertTrue(MorningForecastText.isRequest("Prognose für morgen"))
        XCTAssertFalse(MorningForecastText.isRequest("Wie war mein Schlaf?"))
        XCTAssertFalse(MorningForecastText.isRequest("Plane meine Woche"))
    }
}
