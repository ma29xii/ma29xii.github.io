import XCTest
@testable import Forma

final class PlusUsageTests: XCTestCase {
    func testNoUsageShowsFiveSuggestions() {
        let fallback: [QuickAction] = [.water, .weight, .mood, .track, .caffeine, .sleepPlan]
        XCTAssertEqual(PlusUsage.shown(counts: [:], fallback: fallback), Array(fallback.prefix(5)))
    }

    func testOneUsedActionStillFillsMenuWithSuggestions() {
        let shown = PlusUsage.shown(counts: ["scan": 1], fallback: [.water, .weight, .mood, .track])
        XCTAssertEqual(shown.count, PlusUsage.shownCount)
        XCTAssertEqual(shown.first, .scan)
        XCTAssertEqual(Set(shown).count, shown.count, "keine Doppelten")
    }

    func testUsedFirstMostUsedFirstAndAtMostFourUsed() {
        let counts = ["water": 5, "mood": 2, "weight": 9, "scan": 1, "caffeine": 3, "fasting": 1]
        let shown = PlusUsage.shown(counts: counts, fallback: [.track])
        XCTAssertEqual(Array(shown.prefix(4)), [.weight, .water, .caffeine, .mood])
        XCTAssertEqual(shown.count, PlusUsage.shownCount)
        XCTAssertEqual(shown[4], .track, "der fünfte Platz bleibt ein Vorschlag")
    }

    func testIgnoresUnknownKeys() {
        var counts = Dictionary(uniqueKeysWithValues: QuickAction.allCases.map { ($0.rawValue, 1) })
        counts["gibtEsNicht"] = 99
        XCTAssertEqual(PlusUsage.shown(counts: counts, fallback: []).count, PlusUsage.shownCount)
    }

    func testRecordingCountsUpAndDecaysWhenLarge() {
        XCTAssertEqual(PlusUsage.recorded(.water, in: ["water": 2])["water"], 3)
        let big = PlusUsage.recorded(.water, in: ["water": PlusUsage.decayThreshold, "mood": 1])
        XCTAssertEqual(big["water"], (PlusUsage.decayThreshold + 1) / 2)
        XCTAssertNil(big["mood"])
    }

    func testRestExcludesShownAndTraining() {
        let rest = PlusUsage.rest(excluding: [.water])
        XCTAssertFalse(rest.contains(.water))
        XCTAssertFalse(rest.contains(.training))
        XCTAssertTrue(rest.contains(.scan))
    }
}
