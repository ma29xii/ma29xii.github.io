import XCTest
@testable import Forma

/// Konkurrenz-Feedback #1 Erholungszeit, #2 Nickerchen im Schlafwert, #5 RPE/Drop/Korrigieren.
final class FeatureWelle2Tests: XCTestCase {
    private let cal = Calendar.forma
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: #5 RPE, Drop, Korrigieren

    func testRPEIsTenMinusRIR() {
        XCTAssertEqual(SetNotation.rpe(rir: 0), 10)
        XCTAssertEqual(SetNotation.rpe(rir: 2), 8)
        XCTAssertEqual(SetNotation.rpe(rir: 9), 6, "ab 4 übrig ist die Schätzung gedeckelt")
        XCTAssertNil(SetNotation.rpe(rir: nil))
        XCTAssertNil(SetNotation.rpe(rir: -1))
        XCTAssertEqual(SetNotation.text(rir: 2), "RIR 2 · RPE 8")
        XCTAssertEqual(SetNotation.text(rir: 5), "RIR 4+ · RPE 6")
        XCTAssertNil(SetNotation.text(rir: -1))
    }

    @MainActor
    private func workout() -> LiveWorkout {
        let sets = (0..<3).map { _ in LiveSet(weight: 60, reps: 8, isWarmup: false) }
        let w = LiveWorkout(title: "Test", exercises: [LiveExercise(name: "Bankdrücken", muscle: "Brust", restSeconds: 60, sets: sets)])
        w.isDemo = true   // keine Systemaufrufe
        return w
    }

    @MainActor
    func testReopenSetMakesDoneSetEditableAgain() {
        let w = workout()
        w.completeCurrentSet()
        XCTAssertTrue(w.exercises[0].sets[0].done)
        w.reopenSet(exercise: 0, set: 0)
        XCTAssertFalse(w.exercises[0].sets[0].done)
        XCTAssertEqual(w.exerciseIndex, 0)
        XCTAssertEqual(w.setIndex, 0)
        w.reopenSet(exercise: 0, set: 2)   // offener Satz: nichts passiert
        XCTAssertEqual(w.setIndex, 0)
        w.reopenSet(exercise: 5, set: 0)   // ungültiger Index: kein Absturz
    }

    @MainActor
    func testDropToggleOnlyForOpenWorkSets() {
        let w = workout()
        w.toggleDrop(exercise: 0, set: 1)
        XCTAssertTrue(w.exercises[0].sets[1].isDrop)
        w.toggleDrop(exercise: 0, set: 1)
        XCTAssertFalse(w.exercises[0].sets[1].isDrop)
        w.exercises[0].sets[2].isWarmup = true
        w.toggleDrop(exercise: 0, set: 2)
        XCTAssertFalse(w.exercises[0].sets[2].isDrop, "Aufwärmsätze sind keine Drop-Sätze")
    }

    func testOldDraftWithoutDropKeyStillDecodes() throws {
        let json = #"{"id":"7B5C3C2E-0C0F-4E57-9F71-7D8E7F0B1A11","weight":50,"reps":5,"isWarmup":false,"done":true}"#
        let set = try JSONDecoder().decode(LiveSet.self, from: Data(json.utf8))
        XCTAssertFalse(set.isDrop)
    }

    // MARK: #2 Nickerchen im Schlafwert

    private func night(asleep hours: Double) -> SleepNight {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return SleepNight(start: start, end: start.addingTimeInterval((hours + 0.5) * 3600), segments: [], reportedAsleep: hours * 3600)
    }

    func testNapCreditRaisesOnlyTheDurationPart() throws {
        let short = night(asleep: 6)
        let plain = try XCTUnwrap(SleepScoreBreakdown.make(short, need: 8 * 3600))
        let napped = try XCTUnwrap(SleepScoreBreakdown.make(short, need: 8 * 3600, napCredit: ScoreEngine.napCredit(60 * 60)))
        XCTAssertGreaterThan(napped.duration.points, plain.duration.points)
        XCTAssertEqual(napped.efficiency.points, plain.efficiency.points, accuracy: 0.0001)
        XCTAssertGreaterThan(ScoreEngine.sleepScore(short, need: 8 * 3600, napCredit: 30 * 60),
                             ScoreEngine.sleepScore(short, need: 8 * 3600))
    }

    func testNapCreditNeverPushesDurationAboveFullPoints() throws {
        let full = try XCTUnwrap(SleepScoreBreakdown.make(night(asleep: 8), need: 8 * 3600, napCredit: 45 * 60))
        XCTAssertEqual(full.duration.points, 60, accuracy: 0.0001)
        let tiny = try XCTUnwrap(SleepScoreBreakdown.make(night(asleep: 6), need: 8 * 3600, napCredit: ScoreEngine.napCredit(5 * 60)))
        let none = try XCTUnwrap(SleepScoreBreakdown.make(night(asleep: 6), need: 8 * 3600))
        XCTAssertEqual(tiny.duration.points, none.duration.points, accuracy: 0.0001, "unter 10 Minuten gibt es keine Gutschrift")
    }

    // MARK: #1 Erholungszeit

    private func session(endedHoursAgo: Double, minutes: Double, kcal: Double, strength: Bool = false) -> WorkoutSummary {
        let end = now.addingTimeInterval(-endedHoursAgo * 3600)
        return WorkoutSummary(name: "Training", start: end.addingTimeInterval(-minutes * 60), duration: minutes * 60,
                              energy: kcal, isStrength: strength)
    }

    private func days(_ workouts: [WorkoutSummary]) -> [DayMetrics] {
        workouts.map { DayMetrics(date: cal.startOfDay(for: $0.start), workouts: [$0]) }
    }

    func testNoWorkoutGivesNoEstimate() {
        XCTAssertNil(RecoveryTimeEstimate.make(days: [], recovery: 60, illness: nil, sickMode: false, now: now))
        let tooShort = days([session(endedHoursAgo: 2, minutes: 10, kcal: 80)])
        XCTAssertNil(RecoveryTimeEstimate.make(days: tooShort, recovery: 60, illness: nil, sickMode: false, now: now))
    }

    func testOldWorkoutMeansReady() throws {
        let all = days([session(endedHoursAgo: 90, minutes: 45, kcal: 400)])
        let e = try XCTUnwrap(RecoveryTimeEstimate.make(days: all, recovery: 60, illness: nil, sickMode: false, now: now))
        XCTAssertTrue(e.isReady)
        XCTAssertEqual(e.hoursLeft, 0)
    }

    func testFreshHardWorkoutTakesLongerThanFreshEasyOne() throws {
        let usual = (1...5).map { session(endedHoursAgo: Double($0) * 48 + 20, minutes: 45, kcal: 400) }
        let easy = try XCTUnwrap(RecoveryTimeEstimate.make(days: days(usual + [session(endedHoursAgo: 1, minutes: 25, kcal: 150)]),
                                                           recovery: 60, illness: nil, sickMode: false, now: now))
        let hard = try XCTUnwrap(RecoveryTimeEstimate.make(days: days(usual + [session(endedHoursAgo: 1, minutes: 120, kcal: 1_100)]),
                                                           recovery: 60, illness: nil, sickMode: false, now: now))
        XCTAssertGreaterThan(hard.hoursLeft, easy.hoursLeft)
        XCTAssertLessThanOrEqual(Double(hard.hoursLeft), RecoveryTimeEstimate.maximumHours)
    }

    func testLowRecoveryAndSickModeExtendTheTime() throws {
        let all = days([session(endedHoursAgo: 1, minutes: 45, kcal: 400)])
        let good = try XCTUnwrap(RecoveryTimeEstimate.make(days: all, recovery: 80, illness: nil, sickMode: false, now: now))
        let low = try XCTUnwrap(RecoveryTimeEstimate.make(days: all, recovery: 20, illness: nil, sickMode: false, now: now))
        let sick = try XCTUnwrap(RecoveryTimeEstimate.make(days: all, recovery: 80, illness: nil, sickMode: true, now: now))
        XCTAssertGreaterThan(low.hoursLeft, good.hoursLeft)
        XCTAssertGreaterThan(sick.hoursLeft, good.hoursLeft)
        XCTAssertLessThanOrEqual(low.reasons.count, 3)
    }

    func testTitleSwitchesToDaysFromOneDayOn() {
        let ready = Date.now
        XCTAssertEqual(RecoveryTimeEstimate(readyAt: ready, hoursLeft: 0, reasons: []).title, "Bereit für hartes Training")
        XCTAssertEqual(RecoveryTimeEstimate(readyAt: ready, hoursLeft: 10, reasons: []).title, "Bereit in etwa 10 h")
        XCTAssertEqual(RecoveryTimeEstimate(readyAt: ready, hoursLeft: 48, reasons: []).title, "Bereit in etwa 2 Tagen")
    }
}
