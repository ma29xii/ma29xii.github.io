import XCTest
@testable import Forma

/// F11: Einkaufsgang und Einkaufs-Erinnerung.
final class F11FoodShoppingTests: XCTestCase {
    private func line(_ name: String, group: ShoppingGroup, bought: Bool = false) -> ShoppingLine {
        ShoppingLine(id: name, name: name, brand: nil, group: group,
                     quantity: ShoppingQuantity(kind: .grams, value: 100), entryIDs: [UUID()], bought: bought)
    }

    func testStepsFollowTheStoreOrderAndSkipEmptyGroups() {
        let steps = FoodShoppingSteps.steps(from: [line("Milch", group: .dairy), line("Apfel", group: .produce),
                                                   line("Reis", group: .pantry)])
        XCTAssertEqual(steps.map(\.group), [.produce, .dairy, .pantry])
    }

    func testFirstOpenSkipsFinishedGroups() {
        let steps = FoodShoppingSteps.steps(from: [line("Apfel", group: .produce, bought: true),
                                                   line("Milch", group: .dairy)])
        XCTAssertEqual(FoodShoppingSteps.firstOpen(steps), 1)
        XCTAssertEqual(steps[1].openCount, 1)
    }

    func testFirstOpenIsZeroWhenEverythingIsBoughtOrEmpty() {
        let steps = FoodShoppingSteps.steps(from: [line("Apfel", group: .produce, bought: true)])
        XCTAssertEqual(FoodShoppingSteps.firstOpen(steps), 0)
        XCTAssertEqual(FoodShoppingSteps.firstOpen([]), 0)
    }

    func testReminderComponentsRepeatWeeklyAtTheChosenTime() {
        let parts = FoodShoppingReminder.components(weekday: 7, minutes: 9 * 60 + 30)
        XCTAssertEqual(parts.weekday, 7)
        XCTAssertEqual(parts.hour, 9)
        XCTAssertEqual(parts.minute, 30)
    }

    func testInvalidReminderValuesFallBackToTheDefaults() {
        let parts = FoodShoppingReminder.components(weekday: 0, minutes: 99_999)
        XCTAssertEqual(parts.weekday, FoodShoppingReminder.defaultWeekday)
        XCTAssertEqual(parts.hour, FoodShoppingReminder.defaultMinutes / 60)
    }
}
