import XCTest
@testable import Forma

final class F16FoodAmountsTests: XCTestCase {
    func testEveryBuiltInRecipeHasAmountsForAllItsIngredients() {
        for recipe in MealPlanLogic.recipes {
            let amounts = FoodRecipeAmounts.table[recipe.name]
            XCTAssertNotNil(amounts, recipe.name)
            XCTAssertEqual(Set(amounts.map { Array($0.keys) } ?? []), Set(recipe.ingredients), recipe.name)
        }
    }

    func testAmountsScaleWithPortionsAndRound() throws {
        let full = try XCTUnwrap(FoodRecipeAmounts.quantity(dish: "Hähnchen-Reis-Bowl mit Brokkoli", ingredient: "Basmatireis", portions: 1))
        XCTAssertEqual(full.value, 130)
        let part = try XCTUnwrap(FoodRecipeAmounts.quantity(dish: "Hähnchen-Reis-Bowl mit Brokkoli", ingredient: "Basmatireis", portions: 0.75))
        XCTAssertEqual(part.value, 100, "97,5 g auf 5 g gerundet")
        XCTAssertNil(FoodRecipeAmounts.quantity(dish: "Unbekannt", ingredient: "Reis", portions: 1))
        XCTAssertNil(FoodRecipeAmounts.quantity(dish: "Spinat-Rührei mit Bratkartoffeln", ingredient: "Reis", portions: 1))
        XCTAssertNil(FoodRecipeAmounts.quantity(dish: "Spinat-Rührei mit Bratkartoffeln", ingredient: "Eier", portions: 0))
    }

    func testPiecesAndKilogramText() {
        XCTAssertEqual(ShoppingQuantity(kind: .pieces, value: 2.2).text, "3 Stück")
        XCTAssertEqual(ShoppingQuantity(kind: .grams, value: 1_200).text, FoodText.number(1.2, digits: 2) + " kg")
    }

    func testTwoDishesMergeSharedIngredients() throws {
        let day = Calendar.forma.startOfDay(for: .now)
        let rice = try XCTUnwrap(MealPlanLogic.recipes.first { $0.name == "Garnelen-Reispfanne mit Paprika" })
        let turkey = try XCTUnwrap(MealPlanLogic.recipes.first { $0.name == "Putenpfanne mit Gemüsereis" })
        let a = try XCTUnwrap(MealPlanLogic.item(for: rice, day: day, meal: .dinner).entry)
        let b = try XCTUnwrap(MealPlanLogic.item(for: turkey, day: day, meal: .lunch).entry)
        let lines = FoodPlanLogic.shoppingLines(from: [a, b], today: day)
        XCTAssertEqual(lines.filter { $0.name == "Reis" }.count, 1)
        XCTAssertEqual(lines.first { $0.name == "Reis" }?.quantity.text, "250 g")
        XCTAssertEqual(lines.first { $0.name == "Paprika" }?.quantity.text, "200 g")
    }
}
