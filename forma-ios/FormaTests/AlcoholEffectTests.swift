import XCTest
@testable import Forma

final class AlcoholEffectTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    func testDrinkNightsShowHigherPulseAndLowerHRV() throws {
        // Alkohol an den Tagen 1, 3, 5 (Abstand 0 = heute): die Nacht danach steht unter dem Folgetag.
        let drinkDays: Set<Int> = [20, 18, 16, 14]
        let days = (0..<20).map { offset in
            let afterDrink = drinkDays.contains(offset + 1)
            return DayMetrics(date: today.adding(days: -offset), hrv: afterDrink ? 45 : 60, restingHR: afterDrink ? 62 : 55)
        }
        let alcohol = Dictionary(uniqueKeysWithValues: drinkDays.map { (today.adding(days: -$0), 30.0) })
        let result = try XCTUnwrap(AlcoholEffect.evaluate(days: days, alcoholByDay: alcohol))
        XCTAssertEqual(try XCTUnwrap(result.restingHRDelta), 7, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(result.hrvChange), -0.25, accuracy: 0.001)
        XCTAssertTrue(result.showsEffect)
    }

    func testTooFewAlcoholNightsGiveNoResult() {
        let days = (0..<20).map { DayMetrics(date: today.adding(days: -$0), hrv: 60, restingHR: 55) }
        XCTAssertNil(AlcoholEffect.evaluate(days: days, alcoholByDay: [today.adding(days: -5): 20]))
    }
}
