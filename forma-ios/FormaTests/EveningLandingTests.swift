import XCTest
@testable import Forma

final class EveningLandingTests: XCTestCase {
    private let bed = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testStepsCountBackwardFromBedtime() {
        let landing = EveningLanding(bed: bed)
        XCTAssertEqual(landing.items.map(\.step), [.lastMeal, .windDown, .lightsOut])
        XCTAssertEqual(landing.time(of: .lightsOut), bed)
        XCTAssertEqual(landing.time(of: .windDown), bed.addingTimeInterval(-45 * 60))
        XCTAssertEqual(landing.time(of: .lastMeal), bed.addingTimeInterval(-3 * 3600))
    }

    func testImplausibleMealLeadFallsBackToDefault() {
        for lead in [0, -3600, 30 * 60, 9 * 3600] as [TimeInterval] {
            XCTAssertEqual(EveningLanding(bed: bed, mealLead: lead).time(of: .lastMeal),
                           bed.addingTimeInterval(-EveningLanding.defaultMealLead), "\(lead)")
        }
    }

    func testFewNightsKeepTheDefaultLead() {
        let samples = (0..<4).map { _ in EveningLanding.Sample(lead: 4 * 3600, sleepScore: 90) }
        XCTAssertEqual(EveningLanding.learnedMealLead(from: samples), EveningLanding.defaultMealLead)
        XCTAssertEqual(EveningLanding.learnedMealLead(from: []), EveningLanding.defaultMealLead)
    }

    func testLeadLearnsFromTheBetterNightsAndIsRoundedAndClamped() {
        // Gute Nächte (Schnitt 3,5 h) gegen schlechte (1 h): die bessere Hälfte entscheidet.
        let good = (0..<3).map { _ in EveningLanding.Sample(lead: 3.5 * 3600, sleepScore: 85) }
        let poor = (0..<3).map { _ in EveningLanding.Sample(lead: 3600, sleepScore: 40) }
        XCTAssertEqual(EveningLanding.learnedMealLead(from: good + poor), 3.5 * 3600)

        let late = (0..<6).map { _ in EveningLanding.Sample(lead: 20 * 60, sleepScore: 80) }
        XCTAssertEqual(EveningLanding.learnedMealLead(from: late), EveningLanding.mealLeadRange.lowerBound)
        let early = (0..<6).map { _ in EveningLanding.Sample(lead: 7 * 3600, sleepScore: 80) }
        XCTAssertEqual(EveningLanding.learnedMealLead(from: early), EveningLanding.mealLeadRange.upperBound)
    }

    func testNightsWithoutScoreAreIgnored() {
        let samples = (0..<6).map { _ in EveningLanding.Sample(lead: 4 * 3600, sleepScore: 0) }
        XCTAssertEqual(EveningLanding.learnedMealLead(from: samples), EveningLanding.defaultMealLead)
    }

    func testSamplesPickTheLastMealBeforeBedAndSkipMealsAfterIt() {
        let dinner = bed.addingTimeInterval(-3 * 3600)
        let snack = bed.addingTimeInterval(-3600)
        let afterBed = bed.addingTimeInterval(600)
        let tooEarly = bed.addingTimeInterval(-10 * 3600)
        let samples = EveningLanding.samples(meals: [tooEarly, dinner, snack, afterBed],
                                             nights: [(bed: bed, score: 80)])
        XCTAssertEqual(samples, [.init(lead: 3600, sleepScore: 80)])
        XCTAssertTrue(EveningLanding.samples(meals: [tooEarly], nights: [(bed: bed, score: 80)]).isEmpty)
        XCTAssertTrue(EveningLanding.samples(meals: [dinner], nights: [(bed: bed, score: 0)]).isEmpty)
    }
}
