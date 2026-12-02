import XCTest
@testable import Forma

/// Essen per Sprache: gesprochene Zahlwörter werden zu einer Mahlzeit-Karte.
final class SpokenMealTests: XCTestCase {
    func testNumberWordsBecomeDigits() {
        XCTAssertEqual(QuickEntry.digitsForNumberWords("Zwei Eier, Toast, Kaffee"), "2 Eier, Toast, Kaffee")
        XCTAssertEqual(QuickEntry.digitsForNumberWords("Ich hatte zwei Eier und einen Toast"), "2 Eier und 1 Toast")
        XCTAssertEqual(QuickEntry.digitsForNumberWords("Einkaufen"), "Einkaufen", "Nur ganze Wörter")
    }

    func testSpokenListBecomesMeal() {
        XCTAssertEqual(QuickEntry.parse("Zwei Eier, Toast, Kaffee"), .meal(items: ["2 Eier", "Toast", "Kaffee"]))
        XCTAssertEqual(QuickEntry.parse("Ich hatte zwei Eier und einen Toast"), .meal(items: ["2 Eier", "1 Toast"]))
        XCTAssertNil(QuickEntry.parse("Was soll ich zum Frühstück essen?"))
    }
}
