import XCTest
@testable import Forma

/// F15: Erststart im Food-Tab.
final class F15FoodOnboardingTests: XCTestCase {
    func testFreshStartHasThreeOpenStepsAndStartsWithTheGoal() {
        let steps = FoodOnboarding.steps(hasGoal: false, hasMeal: false, hasPlan: false)
        XCTAssertEqual(steps.map(\.kind), [.goal, .meal, .plan])
        XCTAssertTrue(FoodOnboarding.isActive(steps))
        XCTAssertEqual(FoodOnboarding.current(steps), .goal)
    }

    func testCurrentStepMovesOnWhenEarlierOnesAreDone() {
        XCTAssertEqual(FoodOnboarding.current(FoodOnboarding.steps(hasGoal: true, hasMeal: false, hasPlan: false)), .meal)
        XCTAssertEqual(FoodOnboarding.current(FoodOnboarding.steps(hasGoal: true, hasMeal: true, hasPlan: false)), .plan)
    }

    func testAnOpenStepKeepsTheListAliveEvenIfLaterOnesAreDone() {
        let steps = FoodOnboarding.steps(hasGoal: false, hasMeal: true, hasPlan: true)
        XCTAssertTrue(FoodOnboarding.isActive(steps))
        XCTAssertEqual(FoodOnboarding.current(steps), .goal)
    }

    func testEverythingDoneEndsTheOnboarding() {
        let steps = FoodOnboarding.steps(hasGoal: true, hasMeal: true, hasPlan: true)
        XCTAssertFalse(FoodOnboarding.isActive(steps))
        XCTAssertNil(FoodOnboarding.current(steps))
    }

    func testEachStepHasItsOwnButtonText() {
        let steps = FoodOnboarding.steps(hasGoal: false, hasMeal: false, hasPlan: false)
        XCTAssertEqual(Set(steps.map(\.button)).count, 3)
    }
}
