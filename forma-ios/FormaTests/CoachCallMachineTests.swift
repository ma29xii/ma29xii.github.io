import XCTest
@testable import Forma

/// Der Anruf als Zustandsautomat: Sprecherwechsel, Stumm, Unterbrechen und Dazwischenreden mit simulierten Pegeln.
final class CoachCallMachineTests: XCTestCase {
    private func started() -> CoachCallMachine {
        var machine = CoachCallMachine()
        _ = machine.handle(.start)
        return machine
    }

    private func speaking() -> CoachCallMachine {
        var machine = started()
        _ = machine.handle(.heard("Hallo"))
        _ = machine.handle(.replyReady)
        return machine
    }

    func testStartListensAndIgnoresSecondStart() {
        var machine = CoachCallMachine()
        XCTAssertEqual(machine.handle(.start), [.listen])
        XCTAssertEqual(machine.state, .listening)
        XCTAssertEqual(machine.handle(.start), [])
    }

    func testTurnTakingListenThinkSpeakListen() {
        var machine = started()
        XCTAssertEqual(machine.handle(.heard("Wie war mein Schlaf?")), [.send("Wie war mein Schlaf?")])
        XCTAssertEqual(machine.state, .thinking)
        XCTAssertEqual(machine.handle(.replyReady), [.speak, .listen], "Das Mikrofon bleibt zum Dazwischenreden an")
        XCTAssertEqual(machine.state, .speaking)
        XCTAssertEqual(machine.handle(.speechFinished), [.listen])
        XCTAssertEqual(machine.state, .listening)
    }

    func testFailedReplyReturnsToListening() {
        var machine = started()
        _ = machine.handle(.heard("Frage"))
        XCTAssertEqual(machine.handle(.replyFailed), [.listen])
        XCTAssertEqual(machine.state, .listening)
        XCTAssertEqual(machine.handle(.replyFailed), [], "Ohne offene Frage nichts zu tun")
    }

    func testEchoWhileSpeakingIsDiscarded() {
        var machine = speaking()
        XCTAssertEqual(machine.handle(.heard("Echo der eigenen Stimme")), [.listen])
        XCTAssertEqual(machine.state, .speaking)
    }

    func testBargeInNeedsLoudVoiceForSeveralFrames() {
        var machine = speaking()
        for _ in 0..<(CoachCallMachine.bargeInFrames - 1) { XCTAssertEqual(machine.handle(.level(0.9)), []) }
        XCTAssertEqual(machine.handle(.level(0.1)), [], "Eine Pause setzt den Zähler zurück")
        for _ in 0..<(CoachCallMachine.bargeInFrames - 1) { XCTAssertEqual(machine.handle(.level(0.9)), []) }
        XCTAssertEqual(machine.state, .speaking)
        XCTAssertEqual(machine.handle(.level(0.9)), [.stopSpeaking, .listen])
        XCTAssertEqual(machine.state, .listening)
    }

    func testQuietLevelsNeverInterrupt() {
        var machine = speaking()
        for _ in 0..<100 { XCTAssertEqual(machine.handle(.level(CoachCallMachine.bargeInLevel - 0.01)), []) }
        XCTAssertEqual(machine.state, .speaking)
    }

    func testLevelsOutsideSpeakingAreIgnored() {
        var machine = started()
        for _ in 0..<20 { XCTAssertEqual(machine.handle(.level(1)), []) }
        XCTAssertEqual(machine.state, .listening)
    }

    func testTapInterruptsOnlyWhileSpeaking() {
        var machine = started()
        XCTAssertEqual(machine.handle(.interrupt), [])
        machine = speaking()
        XCTAssertEqual(machine.handle(.interrupt), [.stopSpeaking, .listen])
        XCTAssertEqual(machine.state, .listening)
    }

    func testMuteStopsMicrophoneAndBlocksUtterances() {
        var machine = started()
        XCTAssertEqual(machine.handle(.toggleMute), [.stopListening])
        XCTAssertTrue(machine.isMuted)
        XCTAssertEqual(machine.handle(.heard("sollte nicht ankommen")), [])
        XCTAssertEqual(machine.state, .listening)
        XCTAssertEqual(machine.handle(.toggleMute), [.listen])
        XCTAssertFalse(machine.isMuted)
    }

    func testMutedCallDoesNotListenAfterAnswerAndNeverBargesIn() {
        var machine = started()
        _ = machine.handle(.heard("Frage"))
        _ = machine.handle(.toggleMute)
        XCTAssertEqual(machine.handle(.replyReady), [.speak])
        for _ in 0..<20 { XCTAssertEqual(machine.handle(.level(1)), []) }
        XCTAssertEqual(machine.handle(.speechFinished), [])
        XCTAssertEqual(machine.state, .listening)
    }

    func testMuteWhileOffDoesNothingAndEndResets() {
        var machine = CoachCallMachine()
        XCTAssertEqual(machine.handle(.toggleMute), [])
        XCTAssertFalse(machine.isMuted)
        machine = speaking()
        _ = machine.handle(.toggleMute)
        XCTAssertEqual(machine.handle(.end), [.stopListening, .stopSpeaking])
        XCTAssertEqual(machine.state, .off)
        XCTAssertFalse(machine.isMuted)
    }

    // MARK: Timer und Kontext-Chip

    func testTimerParsing() {
        XCTAssertEqual(QuickEntry.parse("Timer 10 Minuten"), .timer(minutes: 10))
        XCTAssertEqual(QuickEntry.parse("Erinnere mich in 2 Stunden"), .timer(minutes: 120))
        XCTAssertEqual(QuickEntry.parse("timer auf 45 min"), .timer(minutes: 45))
        XCTAssertNil(QuickEntry.parse("Timer 0 Minuten"))
        XCTAssertNil(QuickEntry.parse("Timer 5000 Minuten"))
        XCTAssertEqual(QuickEntry.timer(minutes: 120).summary, "Timer: 2 h")
        XCTAssertEqual(QuickEntry.timer(minutes: 45).summary, "Timer: 45 min")
        XCTAssertNil(QuickEntry.timer(minutes: 5).action, "Ein Timer hat kein Blatt zum Ändern")
        XCTAssertTrue(QuickEntry.timer(minutes: 5).savesDirectly)
    }

    func testContextChipNamesThePageAndSendsNoValues() {
        XCTAssertEqual(CoachContextChip.title(for: .food), "Food")
        XCTAssertEqual(CoachContextChip.hint(for: .health), "Die Person kommt gerade von der Seite Health.")
        XCTAssertFalse(CoachContextChip.hint(for: .today).contains(where: \.isNumber))
    }
}
