import XCTest
@testable import Forma

/// Bewegung des Orb und Lautstärke-Rechnung des Anrufs.
final class CoachOrbTests: XCTestCase {
    func testThinkingIsFastestAndIdleCalmest() {
        let speeds = [CoachCallState.off, .listening, .speaking, .thinking].map(CoachOrbMotion.speed(for:))
        XCTAssertEqual(speeds, speeds.sorted())
    }

    func testListeningEnergyFollowsVoiceAndIsClamped() {
        let quiet = CoachOrbMotion.targetEnergy(for: .listening, level: 0, time: 0)
        let loud = CoachOrbMotion.targetEnergy(for: .listening, level: 1, time: 0)
        XCTAssertLessThan(quiet, loud)
        XCTAssertEqual(CoachOrbMotion.targetEnergy(for: .listening, level: 7, time: 0), loud)
        XCTAssertEqual(CoachOrbMotion.targetEnergy(for: .listening, level: -1, time: 0), quiet)
    }

    func testSpeakingStaysInRangeAndOnlyThinkingIsWarm() {
        for step in 0..<200 {
            let energy = CoachOrbMotion.targetEnergy(for: .speaking, level: 0, time: Double(step) * 0.07)
            XCTAssertTrue((0.2...0.8).contains(energy))
        }
        XCTAssertEqual(CoachOrbMotion.targetWarmth(for: .thinking), 1)
        XCTAssertEqual(CoachOrbMotion.targetWarmth(for: .speaking), 0)
    }

    func testEasingRisesFasterThanItFallsAndNeverOvershoots() {
        let up = CoachOrbMotion.eased(0, toward: 1, dt: 0.05)
        let down = 1 - CoachOrbMotion.eased(1, toward: 0, dt: 0.05)
        XCTAssertGreaterThan(up, down)
        XCTAssertLessThanOrEqual(CoachOrbMotion.eased(0.4, toward: 1, dt: 10), 1)
        XCTAssertEqual(CoachOrbMotion.eased(0.4, toward: 1, dt: 0), 0.4)
    }

    func testClockAdvancesPhaseAndSnapsWithoutMotion() {
        let clock = CoachOrbClock()
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        _ = clock.advance(to: start, state: .thinking, level: 0, snap: false)
        let next = clock.advance(to: start.addingTimeInterval(0.1), state: .thinking, level: 0, snap: false)
        XCTAssertGreaterThan(next.phase, 0)
        XCTAssertGreaterThan(next.warmth, 0)

        let still = clock.advance(to: start.addingTimeInterval(0.2), state: .listening, level: 1, snap: true)
        XCTAssertEqual(still.phase, 0)
        XCTAssertEqual(still.energy, CoachOrbMotion.targetEnergy(for: .listening, level: 1, time: 0))
        XCTAssertEqual(still.warmth, 0)
    }

    func testMicrophoneLevelMapping() {
        XCTAssertEqual(CoachDictation.level(fromRMS: 0), 0)
        XCTAssertEqual(CoachDictation.level(fromRMS: 1), 1)
        XCTAssertEqual(CoachDictation.level(fromRMS: 0.01), 0.25, accuracy: 0.001)
        XCTAssertEqual(CoachDictation.smoothed(previous: 0.5, new: 0.9), 0.9)
        XCTAssertEqual(CoachDictation.smoothed(previous: 0.5, new: 0.1), 0.41, accuracy: 0.001)
    }

    func testWordImpulseDecaysWhileSpeaking() {
        let fresh = CoachOrbMotion.targetEnergy(for: .speaking, level: 0, time: 0, sinceWord: 0)
        let later = CoachOrbMotion.targetEnergy(for: .speaking, level: 0, time: 0, sinceWord: 0.6)
        XCTAssertGreaterThan(fresh, later)
        XCTAssertGreaterThanOrEqual(later, 0.4)
        XCTAssertLessThanOrEqual(fresh, 0.8)
    }

    func testReactionRingRunsOnceAndNeverWithReducedMotion() {
        let clock = CoachOrbClock()
        let at = Date(timeIntervalSinceReferenceDate: 5000)
        let mid = clock.advance(to: at.addingTimeInterval(0.35), state: .thinking, level: 0, snap: false, reactedAt: at)
        XCTAssertEqual(mid.reaction ?? -1, 0.5, accuracy: 0.001)
        let done = clock.advance(to: at.addingTimeInterval(1), state: .thinking, level: 0, snap: false, reactedAt: at)
        XCTAssertNil(done.reaction)
        let still = clock.advance(to: at.addingTimeInterval(0.35), state: .thinking, level: 0, snap: true, reactedAt: at)
        XCTAssertNil(still.reaction)
    }

    func testPreviewStateFromLaunchArguments() {
        XCTAssertEqual(CoachCallState.preview(arguments: ["app", "-orbState", "listening"]), .listening)
        XCTAssertEqual(CoachCallState.preview(arguments: ["-orbState", "idle"]), .off)
        XCTAssertNil(CoachCallState.preview(arguments: ["-orbState"]))
        XCTAssertNil(CoachCallState.preview(arguments: ["-orbState", "lila"]))
        XCTAssertNil(CoachCallState.preview(arguments: []))
    }
}
