import UIKit
import XCTest
@testable import Forma

/// F8: Mahlzeiten des Food-Tabs mit getrennten erfassten und geplanten kcal.
final class F8FoodMealDayTests: XCTestCase {
    private func row(_ id: String, kcal: Double?, planned: Bool = false) -> FoodMealRow {
        FoodMealRow(id: id, title: id, kcal: kcal, isPlanned: planned)
    }

    func testOneMealADayShowsOnlyDinnerUntilOthersHaveEntries() {
        XCTAssertEqual(FoodMealDay.sections(rows: [], mealsPerDay: 1).map(\.meal), [.dinner])
        let rows = [(meal: FoodMeal.snack, row: row("a", kcal: 100))]
        XCTAssertEqual(FoodMealDay.sections(rows: rows, mealsPerDay: 1).map(\.meal), [.dinner, .snack])
    }

    func testThreeMealsFollowTheDayOrder() {
        XCTAssertEqual(FoodMealDay.sections(rows: [], mealsPerDay: 3).map(\.meal), [.breakfast, .lunch, .dinner])
    }

    func testLoggedAndPlannedKcalStaySeparate() throws {
        let rows = [(meal: FoodMeal.dinner, row: row("plan", kcal: 600, planned: true)),
                    (meal: FoodMeal.dinner, row: row("eaten", kcal: 250))]
        let dinner = try XCTUnwrap(FoodMealDay.sections(rows: rows, mealsPerDay: 1).first)
        XCTAssertEqual(dinner.logged.known, 250)
        XCTAssertEqual(dinner.planned.known, 600)
        XCTAssertEqual(dinner.rows.map(\.id), ["eaten", "plan"])
    }

    func testMissingKcalMakesTheSumIncomplete() throws {
        let rows = [(meal: FoodMeal.dinner, row: row("x", kcal: nil))]
        let dinner = try XCTUnwrap(FoodMealDay.sections(rows: rows, mealsPerDay: 1).first)
        XCTAssertFalse(dinner.logged.complete)
    }

    func testFractionIsClampedAndSafe() {
        XCTAssertEqual(FoodMealDay.fraction(500, of: 2_000), 0.25)
        XCTAssertEqual(FoodMealDay.fraction(5_000, of: 2_000), 1)
        XCTAssertEqual(FoodMealDay.fraction(.nan, of: 2_000), 0)
        XCTAssertEqual(FoodMealDay.fraction(100, of: 0), 0)
    }
}

/// F8: Portionsregler, Foto-Speicher und Titel „Hauptmahlzeit“.
final class F8FoodPortionPhotoTests: XCTestCase {
    func testPortionSnapsToQuartersInsideTheRange() {
        XCTAssertEqual(FoodPortion.snapped(1.1), 1)
        XCTAssertEqual(FoodPortion.snapped(1.2), 1.25)
        XCTAssertEqual(FoodPortion.snapped(0.1), 0.5)
        XCTAssertEqual(FoodPortion.snapped(9), 2)
        XCTAssertEqual(FoodPortion.snapped(.nan), 1)
    }

    func testOneMealADayIsCalledMainMeal() {
        XCTAssertEqual(FoodMealDay.sections(rows: [], mealsPerDay: 1).first?.title, "Hauptmahlzeit")
        XCTAssertEqual(FoodMealDay.sections(rows: [], mealsPerDay: 2).last?.title, "Abend")
    }

    func testPhotoIsStoredAndDeletedLocally() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 20)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        }
        let file = try XCTUnwrap(FoodPhotoStore.save(image, in: folder))
        XCTAssertNotNil(FoodPhotoStore.load(file, in: folder))
        FoodPhotoStore.delete(file, in: folder)
        XCTAssertNil(FoodPhotoStore.load(file, in: folder))
    }

    func testEntriesWithoutPhotoStayValid() throws {
        let product = FoodProduct(code: "t", name: "Apfel", brand: nil, base: .grams, servingSize: nil,
                                  per100: FoodNutrients(), perServing: FoodNutrients())
        let entry = FoodEntry(meal: .snack, product: product, amount: 100, in: .base, nutrients: FoodNutrients())
        XCTAssertNil(entry.photoFile)
    }
}

/// F8: Tageswechsel, Bearbeiten, Schnell-Kalorien, Woche und Scroll-Leisten.
final class F8FoodTrackingTests: XCTestCase {
    private let cal = Calendar.forma
    private let noon = Calendar.forma.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 14, minute: 30)) ?? .now

    func testNewEntryOnAnotherDayKeepsTheClockTime() throws {
        let past = try XCTUnwrap(cal.date(byAdding: .day, value: -3, to: cal.startOfDay(for: noon)))
        let stamp = FoodLogDate.timestamp(day: past, now: noon)
        XCTAssertTrue(cal.isDate(stamp, inSameDayAs: past))
        XCTAssertEqual(cal.component(.hour, from: stamp), 14)
        XCTAssertEqual(FoodLogDate.timestamp(day: nil, now: noon), noon)
        XCTAssertEqual(FoodLogDate.timestamp(day: cal.startOfDay(for: noon), now: noon), noon)
    }

    func testRescaleScalesAllKnownNutrientsAndIgnoresInvalidAmounts() throws {
        let entry = try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: 200, name: "x", meal: .snack, date: noon))
        entry.protein = 10
        entry.rescale(to: 2)
        XCTAssertEqual(entry.energy, 400)
        XCTAssertEqual(entry.protein, 20)
        XCTAssertNil(entry.fat)
        entry.rescale(to: 0)
        entry.rescale(to: .nan)
        XCTAssertEqual(entry.amount, 2)
    }

    func testQuickKcalEntryHasOnlyEnergyAndADefaultName() throws {
        let entry = try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: 350, name: "  ", meal: .lunch, date: noon))
        XCTAssertEqual(entry.energy, 350)
        XCTAssertEqual(entry.name, "Schnell-Kalorien")
        XCTAssertNil(entry.protein)
        XCTAssertEqual(entry.meal, .lunch)
    }

    func testWeekHasSevenDaysEndingToday() {
        let days = FoodWeek.days(endingAt: noon, entries: [(date: noon, kcal: 500), (date: noon, kcal: nil),
                                                           (date: noon.addingTimeInterval(-86_400), kcal: 300)])
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(days.last?.kcal, 500)
        XCTAssertEqual(days[5].kcal, 300)
        XCTAssertEqual(days[0].kcal, 0)
    }

    func testBarsAppearOnlyWhenScrollingDown() {
        XCTAssertFalse(FoodScrollBars.visible(old: 0, new: 4, current: true))
        XCTAssertTrue(FoodScrollBars.visible(old: 100, new: 140, current: false))
        XCTAssertFalse(FoodScrollBars.visible(old: 140, new: 100, current: true))
        XCTAssertTrue(FoodScrollBars.visible(old: 140, new: 141, current: true))
        XCTAssertFalse(FoodScrollBars.visible(old: 140, new: 141, current: false))
    }
}
