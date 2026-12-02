import XCTest
@testable import Forma

/// Natürliche Eingabe im Coach-Feld und der „Jetzt“-Streifen: beides ersetzt das Plus-Menü.
final class QuickEntryTests: XCTestCase {
    func testWaterNeedsAWordOrUnit() {
        XCTAssertEqual(QuickEntry.parse("Wasser 500"), .water(milliliters: 500))
        XCTAssertEqual(QuickEntry.parse("500 ml"), .water(milliliters: 500))
        XCTAssertEqual(QuickEntry.parse("0,5 l Wasser"), .water(milliliters: 500))
        XCTAssertEqual(QuickEntry.parse("1 liter"), .water(milliliters: 1000))
        XCTAssertNil(QuickEntry.parse("500"), "Eine nackte Zahl ist eine Frage, kein Eintrag")
        XCTAssertNil(QuickEntry.parse("Wasser 9000"), "Unplausible Mengen werden nicht erkannt")
        XCTAssertNil(QuickEntry.parse("Wie viel Wasser soll ich trinken?"))
    }

    func testWeightAcceptsCommaAndRejectsImplausible() {
        XCTAssertEqual(QuickEntry.parse("Gewicht 82,4"), .weight(kilograms: 82.4))
        XCTAssertEqual(QuickEntry.parse("ich wiege 80 kg"), .weight(kilograms: 80))
        XCTAssertNil(QuickEntry.parse("Gewicht 5"))
        XCTAssertNil(QuickEntry.parse("Gewicht 900"))
    }

    func testCaffeine() {
        XCTAssertEqual(QuickEntry.parse("Kaffee"), .caffeine(.cup))
        XCTAssertEqual(QuickEntry.parse(" einen Espresso "), .caffeine(.espresso))
        XCTAssertNil(QuickEntry.parse("Kaffee oder Tee vor dem Training?"))
    }

    func testSummaryAndSheetForChange() {
        XCTAssertEqual(QuickEntry.water(milliliters: 500).summary, "500 ml Wasser")
        XCTAssertEqual(QuickEntry.weight(kilograms: 82.4).summary, "82,4 kg Gewicht")
        XCTAssertEqual(QuickEntry.caffeine(.espresso).action, .caffeine)
        XCTAssertEqual(QuickEntry.water(milliliters: 250).action, .water)
    }

    // MARK: „Jetzt“-Streifen

    func testMorningWithoutWeightSuggestsWeight() {
        let day = NextActionRules.Day(hour: 7)
        XCTAssertEqual(NextActionRules.actions(for: day), [.weight])
        XCTAssertEqual(NextActionRules.actions(for: NextActionRules.Day(hour: 7, hasWeight: true)), [])
    }

    func testMiddayWithoutMealAndLowWater() {
        let day = NextActionRules.Day(hour: 12, waterMilliliters: 300)
        XCTAssertEqual(NextActionRules.actions(for: day), [.track, .water])
        XCTAssertEqual(NextActionRules.actions(for: NextActionRules.Day(hour: 12, hasMeal: true, waterMilliliters: 1500)), [])
    }

    func testEveningOffersBreathingAndNeverMoreThanThree() {
        XCTAssertEqual(NextActionRules.actions(for: NextActionRules.Day(hour: 22, hasMeal: true, waterMilliliters: 2000)), [.breathe])
        let busy = NextActionRules.Day(hour: 10, hasWeight: false, hasMeal: false, waterMilliliters: 0, trainedToday: true)
        XCTAssertLessThanOrEqual(NextActionRules.actions(for: busy).count, NextActionRules.maxActions)
        XCTAssertEqual(Set(NextActionRules.actions(for: busy)).count, NextActionRules.actions(for: busy).count)
    }

    func testChipTitlesFollowTheSituation() {
        let day = NextActionRules.Day(hour: 16, hasMeal: true, trainedToday: true)
        XCTAssertEqual(NextActionRules.title(for: .track, day: day), "Eiweiß nach dem Training")
        XCTAssertEqual(NextActionRules.title(for: .track, day: NextActionRules.Day(hour: 12)), "Essen eintragen")
        XCTAssertEqual(NextActionRules.title(for: .sleepPlan, day: day), QuickAction.sleepPlan.title)
    }

    func testMealFreeTextBecomesACardThatOpensTheTracker() {
        XCTAssertEqual(QuickEntry.parse("2 Eier und Toast"), .meal(items: ["2 Eier", "Toast"]))
        XCTAssertEqual(QuickEntry.parse("200 g Skyr, Banane und Nüsse")?.summary, "200 g Skyr, Banane, Nüsse")
        XCTAssertEqual(QuickEntry.meal(items: ["a", "b"]).action, .track)
        XCTAssertFalse(QuickEntry.meal(items: ["a", "b"]).savesDirectly)
        XCTAssertTrue(QuickEntry.water(milliliters: 300).savesDirectly)
        XCTAssertNil(QuickEntry.parse("2 Eier"), "Ein einzelner Posten bleibt eine Frage")
        XCTAssertNil(QuickEntry.parse("3 Tipps für besseren Schlaf und mehr Energie?"))
    }

    func testEvidenceLinesKeepRealValues() {
        let lines = CoachEvidence.lines(from: "Erholung: 72\nSchlafdauer: 7 h 12 min\nohne Doppelpunkt\nHRV: ")
        XCTAssertEqual(lines.map(\.name), ["Erholung", "Schlafdauer"])
        XCTAssertEqual(lines.map(\.value), ["72", "7 h 12 min"])
        XCTAssertTrue(CoachEvidence.lines(from: "").isEmpty)
    }
}
