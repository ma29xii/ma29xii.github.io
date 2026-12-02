import XCTest
@testable import Forma

final class YearsAccountTests: XCTestCase {
    private func factor(_ id: String, title: String, years: Double) -> BodyAge.Factor {
        BodyAge.Factor(id: id, title: title, systemImage: "heart", valueText: "", referenceText: "", value: 0,
                       displayRange: 0...1, referenceRange: 0...1, coverage: "", years: years,
                       explanation: "", source: "")
    }

    private func result(bodyAge: Double, factors: [BodyAge.Factor]) -> BodyAge.Result {
        BodyAge.Result(age: 40, bodyAge: bodyAge, recent: nil, previous: nil, factors: factors, missing: [],
                       daysWithData: 30, windowDays: 30, confidence: .medium)
    }

    func testAccountIsDifferenceToYesterdayAndSortedByImpact() {
        let yesterday = result(bodyAge: 38.00, factors: [
            factor("sleep", title: "Schlafdauer", years: 0.5),
            factor("steps", title: "Schritte", years: -0.2),
            factor("rhr", title: "Ruhepuls", years: 0.1)
        ])
        let today = result(bodyAge: 37.97, factors: [
            factor("sleep", title: "Schlafdauer", years: 0.4),
            factor("steps", title: "Schritte", years: -0.25),
            factor("rhr", title: "Ruhepuls", years: 0.1)
        ])
        let account = YearsAccount(today: today, yesterday: yesterday)
        XCTAssertEqual(account.years, -0.03, accuracy: 1e-9)
        XCTAssertEqual(account.postings.map(\.id), ["sleep", "steps"])
        XCTAssertEqual(account.postings[0].years, -0.07, accuracy: 1e-9)
        XCTAssertEqual(account.text, "Heute −0,03 Jahre · Schlafdauer, Schritte")
    }

    func testUnchangedDayAndNewFactorIgnored() {
        let yesterday = result(bodyAge: 38, factors: [factor("sleep", title: "Schlafdauer", years: 0.5)])
        let today = result(bodyAge: 38, factors: [
            factor("sleep", title: "Schlafdauer", years: 0.5),
            factor("vo2", title: "VO₂max", years: -1)
        ])
        let account = YearsAccount(today: today, yesterday: yesterday)
        XCTAssertTrue(account.postings.isEmpty)
        XCTAssertEqual(account.text, "Heute unverändert")
    }
}
