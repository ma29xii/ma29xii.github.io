import XCTest
@testable import Forma

final class MealEstimateTests: XCTestCase {
    func testMealFollowsHourOfDay() {
        XCTAssertEqual(MealEstimate.meal(hour: 8), .breakfast)
        XCTAssertEqual(MealEstimate.meal(hour: 12), .lunch)
        XCTAssertEqual(MealEstimate.meal(hour: 19), .dinner)
        XCTAssertEqual(MealEstimate.meal(hour: 23), .snack)
        XCTAssertEqual(MealEstimate.meal(hour: 2), .snack)
    }

    func testEmptyEstimateYieldsNoPortionsAndZeroKcal() {
        XCTAssertNil(MealEstimate.portions(from: []))
        XCTAssertEqual(MealEstimate.totalKcal([]), 0)
    }
}
