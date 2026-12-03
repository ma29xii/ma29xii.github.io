import XCTest
@testable import Forma

/// Einhängen der Hevy-Bausteine: doppelte Progression in der Vorbelegung, Eintippen im Live-Training.
final class HevyEinbauTests: XCTestCase {
    private func plan(weight: Double, increased: Bool = false) -> Progression.Plan {
        Progression.Plan(weight: weight, note: nil, increased: increased)
    }

    func testBelowTopOfRangeRaisesRepTargetByOne() {
        let step = Progression.doubleStep(plan: plan(weight: 60), targetReps: 8, lastWork: [(60, 8), (60, 8), (60, 8)])
        XCTAssertEqual(step.reps, 9)
        XCTAssertNil(step.suggestedWeight)
    }

    func testRepTargetNeverExceedsTopOfRange() {
        let step = Progression.doubleStep(plan: plan(weight: 60), targetReps: 8, lastWork: [(60, 9), (60, 9)])
        XCTAssertEqual(step.reps, 10)
        let capped = Progression.doubleStep(plan: plan(weight: 60), targetReps: 8, lastWork: [(60, 10), (60, 9)])
        XCTAssertLessThanOrEqual(capped.reps, 10)
    }

    func testTopOfRangeEverywhereSuggestsWeightAndKeepsTarget() {
        let step = Progression.doubleStep(plan: plan(weight: 60), targetReps: 8, lastWork: [(60, 10), (60, 10), (60, 11)])
        XCTAssertEqual(step.suggestedWeight, 62.5)
        XCTAssertEqual(step.reps, 8)
        XCTAssertNotNil(step.note)
    }

    func testReserveRuleWinsOverDoubleStep() {
        let step = Progression.doubleStep(plan: plan(weight: 62.5, increased: true), targetReps: 8, lastWork: [(60, 10), (60, 10)])
        XCTAssertEqual(step, Progression.DoubleStep(reps: 8, suggestedWeight: nil, note: nil))
    }

    func testBodyweightAndEmptyHistoryChangeNothing() {
        XCTAssertEqual(Progression.doubleStep(plan: plan(weight: 0), targetReps: 10, lastWork: [(0, 12), (0, 12)]).suggestedWeight, nil)
        XCTAssertEqual(Progression.doubleStep(plan: plan(weight: 0), targetReps: 10, lastWork: [(0, 12)]).reps, 10)
        XCTAssertEqual(Progression.doubleStep(plan: plan(weight: 40), targetReps: 8, lastWork: []).reps, 8)
    }

    func testUnitFactor() {
        XCTAssertEqual(WeightUnit.kg.perKg, 1)
        XCTAssertEqual(WeightUnit.lb.perKg, 2.20462, accuracy: 0.00001)
    }

    @MainActor
    private func workout() -> LiveWorkout {
        let sets = (0..<2).map { _ in LiveSet(weight: 60, reps: 8, isWarmup: false) }
        let w = LiveWorkout(title: "Test", exercises: [LiveExercise(name: "Rudern", muscle: "Rücken", restSeconds: 60, sets: sets)])
        w.isDemo = true
        return w
    }

    @MainActor
    func testSetCurrentWritesTypedValuesWithLimits() {
        let w = workout()
        w.setCurrent(weight: 72.5, reps: 6)
        XCTAssertEqual(w.currentSet?.weight, 72.5)
        XCTAssertEqual(w.currentSet?.reps, 6)
        w.setCurrent(weight: 5_000, reps: 500)
        XCTAssertEqual(w.currentSet?.weight, 1000)
        XCTAssertEqual(w.currentSet?.reps, 100)
        w.setCurrent(weight: -3, reps: 0)
        XCTAssertEqual(w.currentSet?.weight, 1000, "negatives Gewicht wird ignoriert")
        XCTAssertEqual(w.currentSet?.reps, 1)
        w.setCurrent(weight: .nan)
        XCTAssertEqual(w.currentSet?.weight, 1000)
    }

    @MainActor
    func testSetCurrentIgnoresDoneSets() {
        let w = workout()
        w.completeCurrentSet()
        w.reopenSet(exercise: 0, set: 0)
        w.completeCurrentSet()
        let before = w.exercises[0].sets[0].weight
        w.setCurrent(weight: 99)   // aktueller Satz ist jetzt Satz 2, Satz 1 bleibt
        XCTAssertEqual(w.exercises[0].sets[0].weight, before)
    }
}
