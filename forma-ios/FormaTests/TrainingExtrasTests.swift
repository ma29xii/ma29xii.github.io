import XCTest
@testable import Forma

final class TrainingExtrasTests: XCTestCase {
    func testFieldOrderEndsAfterRIR() {
        XCTAssertEqual(SetEntryField.weight.next, .reps)
        XCTAssertEqual(SetEntryField.reps.next, .rir)
        XCTAssertNil(SetEntryField.rir.next)
    }

    func testParsingAcceptsCommaAndRejectsGarbage() {
        XCTAssertEqual(SetEntryParsing.number("72,5"), 72.5)
        XCTAssertNil(SetEntryParsing.number("abc"))
        XCTAssertNil(SetEntryParsing.number("-3"))
        XCTAssertEqual(SetEntryParsing.text(72.5), "72,5")
        XCTAssertEqual(SetEntryParsing.text(80), "80")
    }

    func testNearestLoadableWeight() {
        XCTAssertEqual(PlateCalculator.nearestLoadable(total: 100, bar: 20), 100)
        let near = PlateCalculator.nearestLoadable(total: 101, bar: 20)
        XCTAssertNotNil(near)
        XCTAssertNotNil(PlateMath.perSide(total: near ?? 0, bar: 20))
        XCTAssertNil(PlateCalculator.nearestLoadable(total: 10, bar: 20))
    }

    func testProgressionRaisesWeightAtTopOfRange() {
        let up = ProgressionSuggestion.next(lastSets: [(60, 10), (60, 10), (60, 12)], repRange: 8...10)
        XCTAssertEqual(up, ProgressionSuggestion(weight: 62.5, reps: 8, increased: true))
        let same = ProgressionSuggestion.next(lastSets: [(60, 10), (60, 8)], repRange: 8...10)
        XCTAssertEqual(same, ProgressionSuggestion(weight: 60, reps: 9, increased: false))
        XCTAssertNil(ProgressionSuggestion.next(lastSets: [], repRange: 8...10))
    }
}
