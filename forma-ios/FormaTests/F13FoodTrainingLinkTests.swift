import XCTest
@testable import Forma

/// F13: Essensplan und Trainingsplan gekoppelt.
final class F13FoodTrainingLinkTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// 11. Januar 2027 ist ein Montag.
    private var monday: Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 12))! }

    func testTrainingDayRaisesProteinByFifteenPercent() {
        XCTAssertEqual(FoodTrainingLink.protein(base: 120, isTrainingDay: true), 138)
    }

    func testRestDayKeepsTheBaseTarget() {
        XCTAssertEqual(FoodTrainingLink.protein(base: 120, isTrainingDay: false), 120)
    }

    func testInvalidBaseIsLeftAlone() {
        XCTAssertEqual(FoodTrainingLink.protein(base: 0, isTrainingDay: true), 0)
        XCTAssertTrue(FoodTrainingLink.protein(base: .nan, isTrainingDay: true).isNaN)
    }

    func testRoutineNameComesFromThePlanAndOnlyOnPlannedDays() {
        let plan = TrainingPlan(days: [1: "token-beine"])
        let names = ["token-beine": "Beine"]
        XCTAssertEqual(FoodTrainingLink.routineName(on: monday, plan: plan, nameByToken: names, calendar: calendar), "Beine")
        let tuesday = monday.addingTimeInterval(86_400)
        XCTAssertNil(FoodTrainingLink.routineName(on: tuesday, plan: plan, nameByToken: names, calendar: calendar))
    }

    func testDeletedRoutineCountsAsRestDay() {
        let plan = TrainingPlan(days: [1: "token-weg"])
        XCTAssertNil(FoodTrainingLink.routineName(on: monday, plan: plan, nameByToken: [:], calendar: calendar))
    }

    func testPostTrainingMealFollowsTheTrainingTime() {
        XCTAssertEqual(FoodTrainingLink.postTrainingMeal(meals: 3, trainingHour: 7), .breakfast)
        XCTAssertEqual(FoodTrainingLink.postTrainingMeal(meals: 3, trainingHour: 11), .lunch)
        XCTAssertEqual(FoodTrainingLink.postTrainingMeal(meals: 3), .dinner)
    }

    func testPostTrainingMealFallsBackToTheLastMealOfTheDay() {
        XCTAssertEqual(FoodTrainingLink.postTrainingMeal(meals: 1, trainingHour: 20), .dinner)
        XCTAssertEqual(FoodTrainingLink.postTrainingMeal(meals: 2, trainingHour: 8), .lunch)
    }

    func testPlannerUsesTheHigherProteinOnTrainingDays() {
        var request = MealPlanRequest(days: 2, meals: 1, kcal: 2_000, protein: 100, carbs: 200)
        request.proteinByDay = [115, 100]
        let plan = FoodProteinPlanner.plan(request)
        let trainingDish = plan[0][0]
        XCTAssertEqual(trainingDish.protein * trainingDish.portions, 115, accuracy: trainingDish.protein * 0.125 + 0.01)
    }
}
