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
