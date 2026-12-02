import XCTest
@testable import Forma

final class TrainingHeroTests: XCTestCase {
    func testDurationCountsWorkAndRestButNotTheLastRest() {
        // 3 × 45 s + 2 × 90 s = 315 s → 5 min; zwei solche Übungen = 630 s → 10 min.
        XCTAssertEqual(TrainingHero.estimatedMinutes([(3, 90)]), 5)
        XCTAssertEqual(TrainingHero.estimatedMinutes([(3, 90), (3, 90)]), 10)
        // 5 Übungen à 4 Sätze, 120 s Pause: 5 × (180 + 360) = 2700 s = 45 min.
        XCTAssertEqual(TrainingHero.estimatedMinutes(Array(repeating: (4, 120), count: 5)), 45)
    }

    func testDurationEdgeCases() {
        XCTAssertEqual(TrainingHero.estimatedMinutes([]), 0)
        XCTAssertEqual(TrainingHero.estimatedMinutes([(0, 90)]), 0)
        XCTAssertEqual(TrainingHero.estimatedMinutes([(1, 0)]), 5)
        XCTAssertEqual(TrainingHero.estimatedMinutes([(2, -60)]), 5)
    }

    func testRecoveryHintNamesTheWorstMuscleFirst() {
        XCTAssertNil(TrainingHero.recoveryHint([]))
        XCTAssertEqual(TrainingHero.recoveryHint([("Brust", .fresh), ("Trizeps", .fresh)]), "Alle Muskeln erholt")
        XCTAssertEqual(TrainingHero.recoveryHint([("Brust", .recovering), ("Trizeps", .fresh)]), "Brust erholt sich noch")
        XCTAssertEqual(TrainingHero.recoveryHint([("Brust", .recovering), ("Trizeps", .loaded)]), "Trizeps noch belastet")
    }
}
