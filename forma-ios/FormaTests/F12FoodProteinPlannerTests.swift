import XCTest
@testable import Forma

/// F12: lokale Plan-Erzeugung nach Eiweiß-Ziel und Mahlzeitenzahl.
final class F12FoodProteinPlannerTests: XCTestCase {
    private func request(days: Int = 3, meals: Int = 1, protein: Double = 120, kcal: Double = 2_000) -> MealPlanRequest {
        MealPlanRequest(days: days, meals: meals, kcal: kcal, protein: protein, carbs: 200)
    }

    func testPortionsHitTheProteinTargetInQuarterSteps() {
        let dish = MealPlanDish(name: "Test", ingredients: ["A"], kcal: 1_000, protein: 80, carbs: 50)
        XCTAssertEqual(FoodProteinPlanner.portions(for: dish, proteinTarget: 80), 1)
        XCTAssertEqual(FoodProteinPlanner.portions(for: dish, proteinTarget: 100), 1.25)
    }

    func testPortionsStayInTheReasonableRange() {
        let dish = MealPlanDish(name: "Test", ingredients: ["A"], kcal: 1_000, protein: 80, carbs: 50)
        XCTAssertEqual(FoodProteinPlanner.portions(for: dish, proteinTarget: 400), FoodProteinPlanner.portionRange.upperBound)
        XCTAssertEqual(FoodProteinPlanner.portions(for: dish, proteinTarget: 5), FoodProteinPlanner.portionRange.lowerBound)
        XCTAssertEqual(FoodProteinPlanner.portions(for: dish, proteinTarget: .nan), 1)
    }

    func testTheFirstDishLandsNearTheProteinTarget() throws {
        let plan = FoodProteinPlanner.plan(request(days: 3, meals: 1, protein: 130))
        let dish = try XCTUnwrap(plan.first?.first)
        // Rastergenauigkeit: eine halbe Viertelportion.
        XCTAssertEqual(dish.protein * dish.portions, 130, accuracy: dish.protein * 0.125 + 0.01)
        XCTAssertTrue(FoodProteinPlanner.portionRange.contains(dish.portions))
    }

    func testMealCountDecidesTheNumberOfDishesPerDay() {
        XCTAssertEqual(FoodProteinPlanner.plan(request(meals: 1)).map(\.count), [1, 1, 1])
        XCTAssertEqual(FoodProteinPlanner.plan(request(meals: 2)).map(\.count), [2, 2, 2])
        XCTAssertEqual(FoodProteinPlanner.plan(request(meals: 3)).map(\.count), [3, 3, 3])
    }

    func testDishesDoNotRepeatWithinOneRoundOfRecipes() {
        let names = FoodProteinPlanner.plan(request(days: 7, meals: 1)).flatMap { $0 }.map(\.name)
        XCTAssertEqual(Set(names).count, 7)
    }

    func testAvoidedDishesComeLast() {
        let first = FoodProteinPlanner.dish(proteinTarget: 80)
        let other = FoodProteinPlanner.dish(proteinTarget: 80, avoid: [first.name])
        XCTAssertNotEqual(first.name, other.name)
    }

    func testWithoutAValidProteinGoalTheKcalFallbackPlans() {
        let plain = request(days: 2, meals: 1, protein: 0)
        XCTAssertEqual(FoodProteinPlanner.plan(plain), MealPlanLogic.fallbackPlan(plain))
    }
}
