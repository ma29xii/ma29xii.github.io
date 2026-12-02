import XCTest
@testable import Forma

/// Der Anruf darf bei Doppeltipp, Abbruch und fehlender Hardware nicht abstürzen.
@MainActor
final class CoachCrashGuardTests: XCTestCase {
    func testStopWithoutStartTouchesNothing() {
        let dictation = CoachDictation()
        dictation.stop()
        dictation.stop()
        XCTAssertFalse(dictation.isListening)
    }

    func testEndBeforeStartIsHarmless() {
        let session = CoachVoiceSession()
        session.end()
        session.end(notice: "x")
        XCTAssertFalse(session.isActive)
        XCTAssertEqual(session.endNotice, "x")
    }

    func testRepeatedMachineEventsStayConsistent() {
        var machine = CoachCallMachine()
        _ = machine.handle(.start)
        _ = machine.handle(.start)
        _ = machine.handle(.end)
        _ = machine.handle(.end)
        XCTAssertEqual(machine.state, .off)
        XCTAssertEqual(machine.handle(.speechFinished), [])
    }
}
