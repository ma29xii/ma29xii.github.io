import XCTest
@testable import Forma

final class MealEstimateTests: XCTestCase {
    func testMealFollowsHourOfDay() {
        XCTAssertEqual(MealEstimate.meal(hour: 8), .breakfast)
        XCTAssertEqual(MealEstimate.meal(hour: 12), .lunch)
        XCTAssertEqual(MealEstimate.meal(hour: 19), .dinner)
        XCTAssertEqual(MealEstimate.meal(hour: 23), .snack)
        XCTAssertEqual(MealEstimate.meal(hour: 2), .snack)
    }

    func testEmptyEstimateYieldsNoPortionsAndZeroKcal() {
        XCTAssertNil(MealEstimate.portions(from: []))
        XCTAssertEqual(MealEstimate.totalKcal([]), 0)
    }

    private func guess(_ name: String, grams: Double, kcal: Double) -> FoodGuess {
        FoodGuess(name: name, grams: grams, kcal: kcal, protein: 5, carbs: 10, fat: 2, confidence: 0.8)
    }

    func testCompleteGuessesBecomePortions() {
        let portions = MealEstimate.portions(from: [guess("Reis", grams: 150, kcal: 200), guess("Huhn", grams: 100, kcal: 165)])
        XCTAssertEqual(portions?.count, 2)
    }

    func testOneUnusableGuessRejectsWholeAnswer() {
        let guesses = [guess("Reis", grams: 150, kcal: 200), guess("Kaputt", grams: 0, kcal: 100)]
        XCTAssertNil(MealEstimate.portions(from: guesses))
    }

    func testTotalKcalSumsAndRounds() {
        XCTAssertEqual(MealEstimate.totalKcal([guess("A", grams: 100, kcal: 200.4), guess("B", grams: 100, kcal: 100.4)]), 301)
    }
}
