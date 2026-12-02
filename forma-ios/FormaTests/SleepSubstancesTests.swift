import XCTest
@testable import Forma

final class SleepSubstancesTests: XCTestCase {
    private let bed = Date(timeIntervalSince1970: 1_800_000_000)

    func testHalfLifeHalvesTheAmount() {
        let intake = Caffeine.Intake(time: bed.addingTimeInterval(-5 * 3600), milligrams: 200)
        XCTAssertEqual(Caffeine.remaining([intake], at: bed), 100, accuracy: 0.001)
        XCTAssertEqual(Caffeine.remaining([intake], at: bed.addingTimeInterval(-6 * 3600)), 0)   // noch nicht getrunken
    }

    func testCutoffMatchesTheStudyCalibration() {
        XCTAssertEqual(Caffeine.cutoff(milligrams: 107) / 3600, 8.5, accuracy: 0.2)    // Studie: ≥ 8,8 h
        XCTAssertEqual(Caffeine.cutoff(milligrams: 217.5) / 3600, 13.2, accuracy: 0.5)  // Studie: ≥ 13,2 h
        XCTAssertEqual(Caffeine.cutoff(milligrams: 20), 0)
        XCTAssertEqual(Caffeine.cutoff(milligrams: .nan), 0)
    }

    func testLatestTimeLeavesAtMostTheLimit() {
        let at = Caffeine.latestTime(milligrams: 100, bedtime: bed)
        let left = Caffeine.remaining([.init(time: at, milligrams: 100)], at: bed)
        XCTAssertEqual(left, Caffeine.bedtimeLimitMg, accuracy: 0.01)
    }

    func testHalfLifeIsClamped() {
        let intake = Caffeine.Intake(time: bed.addingTimeInterval(-3 * 3600), milligrams: 100)
        XCTAssertEqual(Caffeine.remaining([intake], at: bed, halfLife: 1), 50, accuracy: 0.001)   // auf 3 h angehoben
        XCTAssertEqual(Caffeine.remaining([intake], at: bed, halfLife: .nan), 100 * pow(0.5, 3.0 / 5.0), accuracy: 0.001)
    }

    func testAlcoholDoseClasses() {
        XCTAssertEqual(Alcohol.doseClass(grams: 20, bodyWeightKg: 80), .low)       // 0,25 g/kg
        XCTAssertEqual(Alcohol.doseClass(grams: 40, bodyWeightKg: 80), .medium)
        XCTAssertEqual(Alcohol.doseClass(grams: 80, bodyWeightKg: 80), .high)
        XCTAssertNil(Alcohol.doseClass(grams: 20, bodyWeightKg: 0))
        XCTAssertNil(Alcohol.doseClass(grams: -1, bodyWeightKg: 80))
    }
}
