import XCTest
@testable import Forma

/// F9: Mahlzeit-Vorlagen und Gewichtstrend.
final class F9FoodTemplateTests: XCTestCase {
    private let noon = Date(timeIntervalSince1970: 1_800_000_000)

    private func entry(_ name: String, kcal: Double, meal: FoodMeal) throws -> FoodEntry {
        try XCTUnwrap(FoodQuickKcalSheet.entry(kcal: kcal, name: name, meal: meal, date: noon))
    }

    func testTemplateKeepsEveryIngredientAndTheTotal() throws {
        let item = try XCTUnwrap(FoodTemplate.item(name: "Frühstück",
                                                   entries: [try entry("Müsli", kcal: 300, meal: .breakfast),
                                                             try entry("Kaffee", kcal: 50, meal: .breakfast)]))
        XCTAssertEqual(item.kind, .template)
        XCTAssertEqual(item.ingredients.count, 2)
        XCTAssertEqual(item.product?.perServing.values[.energy] ?? 0, 350, accuracy: 0.001)
    }

    func testTemplateEntriesGoToTheChosenMealAndDay() throws {
        let item = try XCTUnwrap(FoodTemplate.item(name: "Mittag", entries: [try entry("Pasta", kcal: 600, meal: .lunch)]))
        let later = noon.addingTimeInterval(86_400)
        let logged = FoodTemplate.entries(of: item, meal: .dinner, at: later)
        XCTAssertEqual(logged.map(\.name), ["Pasta"])
        XCTAssertEqual(logged.first?.meal, .dinner)
        XCTAssertEqual(logged.first?.date, later)
        XCTAssertEqual(logged.first?.energy ?? 0, 600, accuracy: 0.001)
    }

    func testEmptyOrNamelessTemplatesAreRejected() throws {
        XCTAssertNil(FoodTemplate.item(name: "x", entries: []))
        XCTAssertNil(FoodTemplate.item(name: "  ", entries: [try entry("Pasta", kcal: 600, meal: .lunch)]))
    }

    func testTrendSmoothsSwingsAndStartsAtTheFirstWeighIn() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let series = FoodAdaptive.trendSeries([(date: start.addingTimeInterval(86_400), kg: 82),
                                               (date: start, kg: 80),
                                               (date: start.addingTimeInterval(2 * 86_400), kg: .nan)])
        XCTAssertEqual(series.map(\.kg).count, 2)
        XCTAssertEqual(series[0].kg, 80, accuracy: 0.0001)
        XCTAssertEqual(series[1].kg, 80.4, accuracy: 0.0001, "0,2 × (82 − 80) über den ersten Wert")
        XCTAssertTrue(FoodAdaptive.trendSeries([]).isEmpty)
    }

    func testScrubSnapsToTheNearestWeighIn() {
        let days = (0..<3).map { noon.addingTimeInterval(Double($0) * 86_400) }
        let hit = ChartScrubRules.nearest(to: days[1].addingTimeInterval(3_600), in: days, at: { $0 })
        XCTAssertEqual(hit, days[1])
    }

    func testReminderSkipsLoggedMealsAndThePast() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let now = calendar.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 10))!
        let slots = FoodMealReminder.plan(now: now, logged: [.lunch], calendar: calendar)
        // Heute nur noch Abend (Mittag ist erfasst, Frühstück vorbei), morgen alle drei.
        XCTAssertEqual(slots.map(\.meal), [.dinner, .breakfast, .lunch, .dinner])
        XCTAssertTrue(slots.allSatisfy { $0.date > now })
    }
}
