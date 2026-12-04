import XCTest
@testable import Forma

final class WakeAdvisorTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_800_000_000 - 1_800_000_000 % 86_400)   // 00:00 UTC
    private func at(_ hour: Double) -> Date { day.addingTimeInterval(hour * 3600) }
    private let need = 8.0 * 3600

    func testPlanFitsWithoutEvent() throws {
        // Jetzt gestern 20:00, Weckzeit 07:00: Bett = 07:00 − 8 h − 15 min = 22:45.
        let advice = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: nil, need: need, now: at(20)))
        XCTAssertEqual(advice.verdict, .planFits)
        XCTAssertEqual(advice.wake, at(31))
        XCTAssertEqual(advice.bed, at(31 - 8.25))
    }

    func testLateEventChangesNothing() throws {
        let advice = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(34), need: need, now: at(20)))
        XCTAssertEqual(advice.verdict, .planFits)
        XCTAssertEqual(advice.wake, at(31))
    }

    func testEarlyEventPullsWakeEarlier() throws {
        // Termin 07:30, 60 min Vorlauf: spätestens 06:30, also 30 min früher als 07:00.
        let advice = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(31.5), need: need, now: at(20)))
        XCTAssertEqual(advice.verdict, .earlier(shift: 30))
        XCTAssertEqual(advice.wake, at(30.5))
        XCTAssertEqual(advice.bed, at(30.5 - 8.25))
    }

    func testTimesAreRoundedDownToFiveMinutes() throws {
        let advice = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(31.5 + 3.0 / 60), routineMinutes: 60,
                                                      need: need, now: at(20)))
        XCTAssertEqual(advice.wake, at(30.5))   // 06:33 → 06:30
    }

    func testShortWhenBedtimeAlreadyPassed() throws {
        // Jetzt 23:30, Wecken 06:30: verfügbar 7 h − 15 min = 6,75 h, Bedarf 8 h → 75 min fehlen.
        let advice = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(31.5), need: need, now: at(23.5)))
        XCTAssertEqual(advice.verdict, .short(shortfall: 75))
    }

    func testInvalidInputGivesNil() {
        XCTAssertNil(WakeAdvisor.advise(plannedWake: at(31), firstEvent: nil, need: 0, now: at(20)))
        XCTAssertNil(WakeAdvisor.advise(plannedWake: at(31), firstEvent: nil, need: .nan, now: at(20)))
        XCTAssertNil(WakeAdvisor.advise(plannedWake: at(19), firstEvent: nil, need: need, now: at(20)))
        // Termin so früh, dass die nötige Weckzeit schon vorbei ist.
        XCTAssertNil(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(20.5), need: need, now: at(20)))
    }

    func testPastEventIsIgnoredAndRoutineIsClamped() throws {
        let past = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(10), need: need, now: at(20)))
        XCTAssertEqual(past.verdict, .planFits)
        let clamped = try XCTUnwrap(WakeAdvisor.advise(plannedWake: at(31), firstEvent: at(31.5), routineMinutes: 5000,
                                                       need: need, now: at(20)))
        XCTAssertEqual(clamped.routineMinutes, 240)
    }
}
