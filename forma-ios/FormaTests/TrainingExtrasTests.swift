import XCTest
import SwiftData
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

final class TrainingPlanTests: XCTestCase {
    @MainActor
    func testTokenSurvivesRenameAndMigratesLegacyNames() throws {
        let container = try ModelContainer(for: Routine.self, RoutineItem.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let routine = Routine(name: "Push")
        container.mainContext.insert(routine)
        try container.mainContext.save()
        let token = TrainingPlan.token(routine)
        XCTAssertTrue(TrainingPlan.isToken(token))
        routine.name = "Push A"
        XCTAssertEqual(TrainingPlan.token(routine), token)

        var plan = TrainingPlan()
        plan.days = [1: "Push", 2: token, 3: "Gelöscht"]
        plan.migrateLegacyNames(["Push": token])
        XCTAssertEqual(plan.days, [1: token, 2: token])
    }

    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    // 2026-12-07 ist ein Montag.
    private let monday = Date(timeIntervalSince1970: 1_796_601_600)

    func testWeekdayIsMondayBased() {
        XCTAssertEqual(TrainingPlan.weekday(of: monday, calendar: cal), 1)
        XCTAssertEqual(TrainingPlan.weekday(of: monday.addingTimeInterval(6 * 86_400), calendar: cal), 7)
    }

    func testNextPlannedDayWrapsAndSkipsMissingRoutines() {
        var plan = TrainingPlan()
        plan.days = [3: "Pull", 5: "Gelöscht"]
        let next = plan.next(from: monday, existing: ["Pull"], calendar: cal)
        XCTAssertEqual(next?.name, "Pull")
        XCTAssertEqual(next?.offset, 2)
        XCTAssertNil(plan.next(from: monday, existing: [], calendar: cal))
    }

    func testPlanRoundTripsThroughDefaults() {
        let d = UserDefaults(suiteName: "plan-test")!
        d.removePersistentDomain(forName: "plan-test")
        var plan = TrainingPlan(); plan.days[2] = "Push"
        plan.save(d)
        XCTAssertEqual(TrainingPlan.load(d), plan)
    }

    func testEveryCatalogExerciseHasTips() {
        for info in ExerciseCatalog.all { XCTAssertFalse(ExerciseTips.tips(for: info.name).isEmpty, info.name) }
    }
}
