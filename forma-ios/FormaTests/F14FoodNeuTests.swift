import XCTest
@testable import Forma

/// F14: Einkaufsliste teilen und Reste-Verwertung.
final class F14FoodNeuTests: XCTestCase {
    private func line(_ name: String, group: ShoppingGroup, bought: Bool = false) -> ShoppingLine {
        ShoppingLine(id: name, name: name, brand: nil, group: group,
                     quantity: ShoppingQuantity(kind: .grams, value: 500), entryIDs: [UUID()], bought: bought)
    }

    // MARK: Teilen

    func testShareTextGroupsByAisleInStoreOrder() {
        let text = FoodShoppingShare.text([line("Milch", group: .dairy), line("Apfel", group: .produce)],
                                          date: Date(timeIntervalSince1970: 1_800_000_000))
        let produce = text.range(of: "Obst und Gemüse")
        let dairy = text.range(of: "Milch, Eier und Käse")
        XCTAssertNotNil(produce)
        XCTAssertNotNil(dairy)
        XCTAssertTrue(produce!.lowerBound < dairy!.lowerBound)
        XCTAssertTrue(text.contains("☐ Apfel – 500 g"))
        XCTAssertTrue(text.hasSuffix("2 Artikel"))
    }

    func testShareTextSkipsBoughtAndIsEmptyWhenAllDone() {
        let text = FoodShoppingShare.text([line("Milch", group: .dairy, bought: true), line("Apfel", group: .produce)])
        XCTAssertFalse(text.contains("Milch"))
        XCTAssertEqual(FoodShoppingShare.text([line("Milch", group: .dairy, bought: true)]), "")
        XCTAssertEqual(FoodShoppingShare.text([]), "")
    }

    // MARK: Reste

    func testParseSplitsTrimsAndDedupes() {
        XCTAssertEqual(FoodLeftovers.parse(" Reis, paprika;Reis\n Hähnchen ,, "), ["Reis", "paprika", "Hähnchen"])
        XCTAssertEqual(FoodLeftovers.parse("  "), [])
    }

    func testMatchingIsLooseForLongWordsAndStrictForShortOnes() {
        XCTAssertTrue(FoodLeftovers.matches("Hähnchen", "Hähnchenbrust"))
        XCTAssertTrue(FoodLeftovers.matches("reis", "Basmatireis"))
        XCTAssertFalse(FoodLeftovers.matches("Ei", "Reis"))
        XCTAssertTrue(FoodLeftovers.matches("ei", "Ei"))
    }

    func testMatchingWorksOnWordsNotLetters() {
        XCTAssertTrue(FoodLeftovers.matches("Tomate", "Tomaten"))
        XCTAssertTrue(FoodLeftovers.matches("Ei", "Eier"))
        XCTAssertTrue(FoodLeftovers.matches("Linsen", "Rote Linsen"))
        XCTAssertTrue(FoodLeftovers.matches("Beeren", "Erdbeeren"))
        XCTAssertFalse(FoodLeftovers.matches("Lachs", "Seelachs"), "anderer Fisch")
        XCTAssertFalse(FoodLeftovers.matches("Kartoffeln", "Süßkartoffeln"), "andere Knolle")
        XCTAssertFalse(FoodLeftovers.matches("Gurke", "Reis"))
    }

    func testSuggestionNeedsTwoIngredientsAndShowsWhatIsMissing() throws {
        let result = FoodLeftovers.suggest(have: ["Hähnchen", "Reis", "Brokkoli"])
        let top = try XCTUnwrap(result.first)
        XCTAssertEqual(top.dish.name, "Hähnchen-Reis-Bowl mit Brokkoli")
        XCTAssertEqual(Set(top.matched), ["Hähnchenbrust", "Basmatireis", "Brokkoli"])
        XCTAssertEqual(top.missing, [], "Öl und Sojasauce zählen als Grundvorrat")
    }

    func testStaplesNeverCountAsMissing() throws {
        let top = try XCTUnwrap(FoodLeftovers.suggest(have: ["Lachs", "Kartoffeln", "Spinat"]).first)
        XCTAssertFalse(top.missing.contains("Zitrone"))
        XCTAssertFalse(top.missing.contains("Butter"))
    }

    func testNothingFitsOneUnrelatedIngredientOrAnEmptyPantry() {
        XCTAssertTrue(FoodLeftovers.suggest(have: []).isEmpty)
        XCTAssertTrue(FoodLeftovers.suggest(have: ["Schokolade", "Gummibärchen"]).isEmpty)
    }

    func testLimitCapsTheList() {
        XCTAssertLessThanOrEqual(FoodLeftovers.suggest(have: ["Reis", "Gurke", "Paprika"], limit: 2).count, 2)
    }
}
