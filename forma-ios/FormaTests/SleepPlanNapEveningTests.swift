import XCTest
@testable import Forma

/// Schlafplan: Nickerchen als Gutschrift, Koffein und Alkohol von heute gegen die Bettzeit.
final class SleepPlanNapEveningTests: XCTestCase {
    private let bed = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: Nickerchen im Plan

    func testNapCreditShortensTonightButNotTheFullNeed() {
        let need = SleepPlanner().need(measured: 8 * 3600, napCredit: ScoreEngine.napCredit(60 * 60))
        XCTAssertEqual(need.duration, 8 * 3600, "voller Bedarf bleibt, der Regler speichert ihn")
        XCTAssertEqual(need.napCredit, 30 * 60)
        XCTAssertEqual(need.tonight, 7.5 * 3600)
    }

    func testNapCreditIsCappedAndIgnoresBadValues() {
        let plan = SleepPlanner()
        XCTAssertEqual(plan.need(measured: 8 * 3600, napCredit: 5 * 3600).napCredit, 45 * 60)
        XCTAssertEqual(plan.need(measured: 8 * 3600, napCredit: -10).napCredit, 0)
        XCTAssertEqual(plan.need(measured: 8 * 3600, napCredit: .nan).napCredit, 0)
        XCTAssertEqual(plan.need(measured: 8 * 3600, napCredit: .infinity).napCredit, 0)
        XCTAssertEqual(plan.need(measured: 8 * 3600).tonight, 8 * 3600, "ohne Nickerchen unverändert")
    }

    func testNapCreditAppliesToManualAndEstimatedNeedToo() {
        var plan = SleepPlanner()
        plan.setManualNeedMinutes(8 * 60)
        let manual = plan.need(measured: nil, napCredit: 30 * 60)
        XCTAssertEqual(manual.tier, .manual)
        XCTAssertEqual(manual.tonight, 7.5 * 3600)
        let estimated = SleepPlanner().need(measured: nil, napCredit: 30 * 60)
        XCTAssertEqual(estimated.tier, .estimated)
        XCTAssertEqual(estimated.tonight, estimated.duration - 30 * 60)
    }

    func testWindowMovesBedLaterByTheCredit() throws {
        let plan = SleepPlanner()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let full = try XCTUnwrap(plan.nextWindow(after: now, sleepNeed: 8 * 3600))
        let napped = try XCTUnwrap(plan.nextWindow(after: now, sleepNeed: plan.need(measured: 8 * 3600, napCredit: 30 * 60).tonight))
        XCTAssertEqual(napped.wake, full.wake)
        XCTAssertEqual(napped.bed.timeIntervalSince(full.bed), 30 * 60, accuracy: 0.001)
    }

    // MARK: Koffein und Alkohol

    func testNothingLoggedGivesNoEvening() {
        XCTAssertNil(SleepEvening.make(caffeine: [], alcohol: [], bed: bed, now: bed.addingTimeInterval(-5 * 3600)))
    }

    func testBedtimeInThePastGivesNoEvening() {
        let intake = Caffeine.Intake(time: bed.addingTimeInterval(-6 * 3600), milligrams: 95)
        XCTAssertNil(SleepEvening.make(caffeine: [intake], alcohol: [], bed: bed, now: bed.addingTimeInterval(60)))
    }

    func testLateCoffeeLeavesTooMuchAtBedtime() throws {
        let now = bed.addingTimeInterval(-4 * 3600)
        let late = Caffeine.Intake(time: bed.addingTimeInterval(-5 * 3600), milligrams: 190)
        let line = try XCTUnwrap(SleepEvening.make(caffeine: [late], alcohol: [], bed: bed, now: now)?.caffeine)
        XCTAssertTrue(line.isOverLimit)
        XCTAssertNil(line.latestCup)
        XCTAssertEqual(line.atBedtime, Caffeine.remaining([late], at: bed), accuracy: 0.0001)
    }

    func testEarlyCoffeeLeavesRoomForALastCup() throws {
        let now = bed.addingTimeInterval(-9 * 3600)
        let early = Caffeine.Intake(time: bed.addingTimeInterval(-17 * 3600), milligrams: 95)
        let line = try XCTUnwrap(SleepEvening.make(caffeine: [early], alcohol: [], bed: bed, now: now)?.caffeine)
        XCTAssertFalse(line.isOverLimit)
        let latest = try XCTUnwrap(line.latestCup)
        XCTAssertLessThan(latest, bed)
    }

    func testOldIntakesAndFutureIntakesAreIgnored() {
        let now = bed.addingTimeInterval(-4 * 3600)
        let old = Caffeine.Intake(time: now.addingTimeInterval(-30 * 3600), milligrams: 300)
        let future = Caffeine.Intake(time: now.addingTimeInterval(3600), milligrams: 300)
        XCTAssertNil(SleepEvening.make(caffeine: [old, future], alcohol: [], bed: bed, now: now))
    }

    func testAlcoholCloseToBedIsFlaggedAndSummed() throws {
        let now = bed.addingTimeInterval(-2 * 3600)
        let drinks = [(date: bed.addingTimeInterval(-5 * 3600), grams: 14.0), (date: bed.addingTimeInterval(-2.5 * 3600), grams: 10.0)]
        let line = try XCTUnwrap(SleepEvening.make(caffeine: [], alcohol: drinks, bed: bed, now: now)?.alcohol)
        XCTAssertEqual(line.grams, 24, accuracy: 0.0001)
        XCTAssertEqual(line.hoursBeforeBed, 2.5, accuracy: 0.0001)
        XCTAssertTrue(line.isTooClose)
    }

    func testAlcoholFarFromBedIsNotFlaggedAndZeroGramsIgnored() throws {
        let now = bed.addingTimeInterval(-3 * 3600)
        let line = try XCTUnwrap(SleepEvening.make(caffeine: [], alcohol: [(date: bed.addingTimeInterval(-6 * 3600), grams: 14)],
                                                   bed: bed, now: now)?.alcohol)
        XCTAssertFalse(line.isTooClose)
        XCTAssertNil(SleepEvening.make(caffeine: [], alcohol: [(date: bed.addingTimeInterval(-6 * 3600), grams: 0),
                                                               (date: bed.addingTimeInterval(-6 * 3600), grams: .nan)],
                                       bed: bed, now: now))
    }
}
