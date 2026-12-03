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
        func run(_ offsets: [CGFloat]) -> [Bool] {
            var s = FoodScrollState()
            return offsets.map { s.update(offset: $0); return s.visible }
        }
        // Runterscrollen: erst nach 24 pt Weg sichtbar.
        XCTAssertEqual(run([0, 10, 20, 30, 40]), [false, false, false, true, true])
        // Gummiband oben (negativ) bleibt versteckt.
        XCTAssertEqual(run([0, -30, -60, -10, 0]), [false, false, false, false, false])
        // Zittern unter 24 pt kippt nichts, auch nicht in sichtbarem Zustand.
        XCTAssertEqual(run([0, 100, 90, 105, 95, 110]), [false, true, true, true, true, true])
        // Hochscrollen um mehr als 24 pt blendet aus; ganz oben sowieso.
        XCTAssertEqual(run([0, 100, 70, 150, 120, 5]), [false, true, false, true, false, false])
        // Wieder runter nach dem Ausblenden braucht erneut 24 pt.
        XCTAssertEqual(run([0, 100, 60, 70, 90]), [false, true, false, false, true])
        // Kein Flackern: Zustand wechselt nur bei Änderung (update meldet true genau dann).
        var s = FoodScrollState()
        XCTAssertFalse(s.update(offset: 5))
        XCTAssertTrue(s.update(offset: 60))
        XCTAssertFalse(s.update(offset: 62))
    }
}

/// F8: Stammessen nach Mahlzeit.
final class F8FoodSuggestTests: XCTestCase {
    private func entry(_ name: String, meal: FoodMeal, day: Int) throws -> FoodEntry {
        let e = try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: 100, name: name, meal: meal,
                                                       date: Date(timeIntervalSince1970: 1_800_000_000 + Double(day) * 86_400)))
        return e
    }

    func testBreakfastFavouritesComeFirstThenTheRest() throws {
        let entries = [try entry("Müsli", meal: .breakfast, day: 1), try entry("Pasta", meal: .dinner, day: 2),
                       try entry("Pasta", meal: .dinner, day: 3), try entry("Pasta", meal: .dinner, day: 4)]
        let result = FoodTracking.frequent(entries, for: .breakfast, limit: 4)
        XCTAssertEqual(result.map(\.name), ["Müsli", "Pasta"])
        XCTAssertEqual(FoodTracking.frequent(entries, for: .breakfast, limit: 1).map(\.name), ["Müsli"])
    }
}

/// F8: adaptiver Energiebedarf.
final class F8FoodAdaptiveTests: XCTestCase {
    private let cal = Calendar.forma
    private let now = Calendar.forma.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9)) ?? .now

    private func day(_ back: Int) -> Date { cal.date(byAdding: .day, value: -back, to: cal.startOfDay(for: now)) ?? now }

    func testStableWeightMeansIntakeEqualsDemand() throws {
        let weights = (1...20).map { (date: day($0), kg: 80.0) }
        let intake = (1...20).map { (day: day($0), kcal: 2_400.0) }
        let estimate = try XCTUnwrap(FoodAdaptive.estimate(weights: weights, intake: intake, now: now))
        XCTAssertEqual(estimate.tdee, 2_400, accuracy: 1)
        XCTAssertEqual(estimate.weeklyChangeKg, 0, accuracy: 0.001)
    }

    func testLosingWeightRaisesDemandAboveIntake() throws {
        let weights = (1...20).map { (date: day($0), kg: 80.0 + Double($0) * 0.05) }
        let intake = (1...20).map { (day: day($0), kcal: 2_000.0) }
        let estimate = try XCTUnwrap(FoodAdaptive.estimate(weights: weights, intake: intake, now: now))
        XCTAssertLessThan(estimate.weeklyChangeKg, 0)
        XCTAssertGreaterThan(estimate.tdee, 2_000)
    }

    func testTooLittleDataGivesNoEstimateAndProgress() {
        let weights = (1...3).map { (date: day($0), kg: 80.0) }
        let intake = (1...4).map { (day: day($0), kcal: 2_000.0) }
        XCTAssertNil(FoodAdaptive.estimate(weights: weights, intake: intake, now: now))
        let progress = FoodAdaptive.progress(weights: weights, intake: intake, now: now)
        XCTAssertEqual(progress.loggedDays, 4)
        XCTAssertEqual(progress.weighIns, 3)
    }

    func testIncompleteDaysDoNotCount() {
        let weights = (1...20).map { (date: day($0), kg: 80.0) }
        let intake = (1...20).map { (day: day($0), kcal: 300.0) }
        XCTAssertNil(FoodAdaptive.estimate(weights: weights, intake: intake, now: now))
    }

    func testTargetAppliesGoalAndRoundsAndWeeklyLimit() {
        XCTAssertEqual(FoodAdaptive.target(tdee: 2_503, weeklyGoalKg: -0.5), 1_950)
        XCTAssertEqual(FoodAdaptive.target(tdee: 1_300, weeklyGoalKg: -0.5), 1_200)
        XCTAssertTrue(FoodAdaptive.canApply(lastApplied: nil, now: now))
        XCTAssertFalse(FoodAdaptive.canApply(lastApplied: now.addingTimeInterval(-3 * 86_400), now: now))
        XCTAssertTrue(FoodAdaptive.canApply(lastApplied: now.addingTimeInterval(-8 * 86_400), now: now))
    }
}

/// F8: Alkohol-Tracking.
final class F8FoodAlcoholTests: XCTestCase {
    func testBeerHasAboutThirteenGramsAlcohol() {
        XCTAssertEqual(FoodAlcohol.presets[0].grams, 13, accuracy: 0.1)
        XCTAssertEqual(FoodAlcohol.grams(milliliters: -5, abv: 5), 0)
    }

    func testEntryKeepsAlcoholAndDaySumAdds() throws {
        let beer = try XCTUnwrap(FoodAlcohol.entry(FoodAlcohol.presets[0], meal: .dinner, date: .now))
        let wine = try XCTUnwrap(FoodAlcohol.entry(FoodAlcohol.presets[1], meal: .dinner, date: .now))
        XCTAssertEqual(beer.energy, 140)
        XCTAssertEqual(FoodAlcohol.grams(of: [beer, wine]), beer.alcoholGrams! + wine.alcoholGrams!, accuracy: 0.001)
        beer.rescale(to: 2)
        XCTAssertEqual(beer.alcoholGrams ?? 0, FoodAlcohol.presets[0].grams * 2, accuracy: 0.001)
    }
}

/// F8: gemerkte Korrekturen der Foto-Schätzung.
final class F8FoodCorrectionsTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let suite = UserDefaults(suiteName: "f8.corrections." + UUID().uuidString) ?? .standard
        return suite
    }

    func testRemembersAndSmoothsCorrections() {
        let d = defaults()
        FoodCorrections.remember(name: "Reis ", guessed: 100, chosen: 150, defaults: d)
        XCTAssertEqual(FoodCorrections.adjusted(200, name: "reis", defaults: d), 300)
        FoodCorrections.remember(name: "Reis", guessed: 100, chosen: 100.0 * 1.0, defaults: d)
        XCTAssertEqual(FoodCorrections.ratio(for: "Reis", defaults: d), 1.5)
    }

    func testIgnoresTinyAndInvalidCorrections() {
        let d = defaults()
        FoodCorrections.remember(name: "Brot", guessed: 100, chosen: 102, defaults: d)
        FoodCorrections.remember(name: "Brot", guessed: 0, chosen: 50, defaults: d)
        XCTAssertNil(FoodCorrections.ratio(for: "Brot", defaults: d))
        XCTAssertEqual(FoodCorrections.adjusted(80, name: "Brot", defaults: d), 80)
    }
}

/// F8: Speisekarten-Modus ordnet nach Rest-Budget.
final class F8FoodMenuTests: XCTestCase {
    private func dish(_ name: String, kcal: Double) throws -> FoodPhotoPortion {
        try XCTUnwrap(FoodPhotoPortion(guess: FoodGuess(name: name, grams: 300, kcal: kcal, protein: 10, carbs: 10, fat: 5, confidence: 0.8)))
    }

    func testFittingDishesComeFirstClosestToTheRest() throws {
        let list = [try dish("Salat", kcal: 300), try dish("Burger", kcal: 900), try dish("Pasta", kcal: 650), try dish("Suppe", kcal: 200)]
        XCTAssertEqual(FoodMenu.ranked(list, remainingKcal: 700).map(\.product.name), ["Pasta", "Salat", "Suppe", "Burger"])
        XCTAssertEqual(FoodMenu.ranked(list, remainingKcal: nil).map(\.product.name), ["Salat", "Burger", "Pasta", "Suppe"])
        XCTAssertEqual(FoodMenu.ranked(list, remainingKcal: -50).map(\.product.name), ["Salat", "Burger", "Pasta", "Suppe"])
    }
}

final class F8FoodWeightMergeTests: XCTestCase {
    func testOwnWeighInWinsOverHealthKitOnTheSameDay() {
        let day = Calendar.forma.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let merged = FoodAdaptive.merged(manual: [(date: day, kg: 80)],
                                         healthKit: [(date: day.addingTimeInterval(3_600), kg: 81), (date: day.addingTimeInterval(-86_400), kg: 82)])
        XCTAssertEqual(merged.map(\.kg), [80, 82])
    }
}

/// F8: Vitamine und Mineralstoffe.
final class F8FoodMicroTests: XCTestCase {
    func testOpenFoodFactsGramsBecomeDisplayUnits() throws {
        let fields: [String: Any] = ["vitamin-c_100g": 0.05, "vitamin-d_100g": "0.000005", "iron_100g": 0.0021,
                                     "calcium_100g": 5.0, "zinc_100g": true]
        let micros = try XCTUnwrap(FoodMicro.values(fromNutriments: fields, suffix: "_100g"))
        XCTAssertEqual(try XCTUnwrap(micros["vitaminC"]), 50, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(micros["vitaminD"]), 5, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(micros["iron"]), 2.1, accuracy: 1e-9)
        XCTAssertNil(micros["calcium"], "mehr als 100 g je 100 g ist ein Datenfehler")
        XCTAssertNil(micros["zinc"])
        XCTAssertNil(FoodMicro.values(fromNutriments: [:], suffix: "_100g"))
    }

    func testEntryScalesMicrosWithAmountAndRescale() throws {
        var product = FoodProduct(code: "1", name: "Orange", brand: nil, base: .grams, servingSize: nil,
                                  per100: FoodNutrients(values: [.energy: 47]), perServing: FoodNutrients())
        product.micros100 = ["vitaminC": 50]
        let entry = FoodEntry(date: .now, meal: .snack, product: product, amount: 200, in: .base,
                              nutrients: FoodNutrients(values: [.energy: 94]))
        XCTAssertEqual(try XCTUnwrap(entry.micros["vitaminC"]), 100, accuracy: 1e-9)
        entry.rescale(to: 100)
        XCTAssertEqual(try XCTUnwrap(entry.micros["vitaminC"]), 50, accuracy: 1e-9)
        let copy = FoodEntry(repeating: entry, at: .now)
        XCTAssertEqual(try XCTUnwrap(FoodMicro.total(of: [entry, copy])[.vitaminC]), 100, accuracy: 1e-9)
    }
}

/// F8: KI-Schätzung der Mikronährstoffe.
final class F8FoodGuessMicroTests: XCTestCase {
    func testParseKeepsOnlyPlausibleKnownMicros() throws {
        let json = #"{"foods":[{"name":"Orange","grams":150,"kcal":70,"protein":1,"carbs":15,"fat":0.2,"confidence":0.8,"micros":{"vitaminC":80,"iron":900,"unbekannt":1}}]}"#
        let guess = try XCTUnwrap(FoodVision.parse(json).first)
        XCTAssertEqual(guess.micros, ["vitaminC": 80])
    }

    func testPortionCarriesMicrosPerHundredGramsIntoTheEntry() throws {
        let guess = FoodGuess(name: "Orange", grams: 200, kcal: 94, protein: 2, carbs: 20, fat: 0.4,
                              confidence: 0.9, micros: ["vitaminC": 100])
        let portion = try XCTUnwrap(FoodPhotoPortion(guess: guess))
        XCTAssertEqual(try XCTUnwrap(portion.product.micros100?["vitaminC"]), 50, accuracy: 1e-9)
        let entry = FoodEntry(date: .now, meal: .snack, product: portion.product, amount: 100, in: .base,
                              nutrients: try XCTUnwrap(portion.product.nutrients(for: 100, in: .base)))
        XCTAssertEqual(try XCTUnwrap(entry.micros["vitaminC"]), 50, accuracy: 1e-9)
    }

    func testTextEstimateRejectsEmptyInput() async {
        do {
            _ = try await FoodVision.estimate(text: "  ", anthropicKey: "k", openAIKey: nil, maySend: { true },
                                              send: { _ in XCTFail("kein Versand"); return Data() })
            XCTFail("leerer Text muss scheitern")
        } catch {}
    }
}
