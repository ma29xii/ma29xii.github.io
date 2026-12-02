import XCTest
@testable import Forma

final class IllnessAssessmentTests: XCTestCase {
    private let calendar = Calendar.forma
    private var today: Date { calendar.startOfDay(for: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!) }

    /// 40 ruhige Tage: Ruhepuls 55 ± 1, HRV 60 ± 3, Atmung 14 ± 0,3, Haut 34 ± 0,1.
    private func calmHistory(days: Int = 40) -> [DayMetrics] {
        (1...days).map { offset in
            let wobble = Double(offset % 3) - 1   // −1, 0, 1
            return DayMetrics(date: today.adding(days: -offset), hrv: 60 + 3 * wobble, restingHR: 55 + wobble,
                              respiratoryRate: 14 + 0.3 * wobble, skinTemperature: 34 + 0.1 * wobble)
        }
    }

    private func day(offset: Int = 0, rhr: Double = 55, hrv: Double = 60, resp: Double = 14, skin: Double = 34) -> DayMetrics {
        DayMetrics(date: today.adding(days: -offset), hrv: hrv, restingHR: rhr, respiratoryRate: resp, skinTemperature: skin)
    }

    func testMedianAndMAD() {
        XCTAssertEqual(IllnessAssessment.median([3, 1, 2]), 2)
        XCTAssertEqual(IllnessAssessment.median([4, 1, 2, 3]), 2.5)
        XCTAssertNil(IllnessAssessment.median([]))
    }

    func testNormalDayIsNormal() throws {
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(), history: calmHistory()))
        XCTAssertEqual(result.level, .normal)
        XCTAssertFalse(result.cusumAlarm)
        XCTAssertEqual(result.confidence, .high)
        XCTAssertTrue(result.confounders.isEmpty)
    }

    func testSingleOutlierIsNotEnough() throws {
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(rhr: 62), history: calmHistory()))
        XCTAssertEqual(result.highCount, 1)
        XCTAssertEqual(result.level, .normal)   // Index (3,5 + 0 + 0 + 0)/4 < 1,5
    }

    func testTwoHighValuesAreSlight() throws {
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(rhr: 60, hrv: 45), history: calmHistory()))
        XCTAssertGreaterThanOrEqual(result.highCount, 2)
        XCTAssertGreaterThanOrEqual(result.level, .slight)
    }

    func testStrongDeviationInAllValuesIsClear() throws {
        let sick = day(rhr: 66, hrv: 38, resp: 16.5, skin: 34.8)
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: sick, history: calmHistory()))
        XCTAssertEqual(result.level, .clear)
        XCTAssertGreaterThanOrEqual(result.index, IllnessAssessment.clearIndex)
        XCTAssertEqual(result.readings.first { $0.metric == .hrv }.map { $0.z > 0 }, true)   // niedrige HRV = Warnrichtung
    }

    func testKnownConfounderDowngradesClearToSlight() throws {
        let sick = day(rhr: 66, hrv: 38, resp: 16.5, skin: 34.8)
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: sick, history: calmHistory(), confounders: [.alcohol]))
        XCTAssertEqual(result.level, .slight)
        XCTAssertEqual(result.confounders, [.alcohol])
    }

    func testShortSleepCountsAsConfounder() throws {
        var sick = day(rhr: 66, hrv: 38, resp: 16.5, skin: 34.8)
        sick.sleep = SleepNight(start: today, end: today.addingTimeInterval(4 * 3600), segments: [], reportedAsleep: 4 * 3600)
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: sick, history: calmHistory()))
        XCTAssertEqual(result.level, .slight)
        XCTAssertTrue(result.confounders.contains(.shortSleep))
    }

    func testTooLittleDataGivesNoResult() {
        XCTAssertNil(IllnessAssessment.evaluate(day: day(), history: calmHistory(days: 10)))   // unter 14 Nächte Normalbereich
        var onlyOne = DayMetrics(date: today)
        onlyOne.restingHR = 70
        XCTAssertNil(IllnessAssessment.evaluate(day: onlyOne, history: calmHistory()))         // unter zwei Messwerte
    }

    func testFloorSigmaPreventsOversensitivityOnFlatBaselines() throws {
        let flat = (1...30).map { DayMetrics(date: today.adding(days: -$0), hrv: 60, restingHR: 55, respiratoryRate: 14, skinTemperature: 34) }
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(rhr: 56), history: flat))
        XCTAssertEqual(try XCTUnwrap(result.readings.first { $0.metric == .restingHR }).z, 0.5, accuracy: 0.001)   // 1 bpm / 2 bpm Boden
    }

    func testLastTwoNightsDoNotShiftTheBaseline() throws {
        var history = calmHistory()
        history[0] = day(offset: 1, rhr: 90, hrv: 20, resp: 20, skin: 36)
        history[1] = day(offset: 2, rhr: 90, hrv: 20, resp: 20, skin: 36)
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(), history: history))
        // Der heutige Wert wird am Normalbereich ohne die zwei auffälligen Nächte gemessen (Index 0). Das CUSUM darf die
        // vergangenen Ausreißer trotzdem melden, bis drei ruhige Nächte folgen.
        XCTAssertEqual(result.index, 0, accuracy: 0.001)
        XCTAssertTrue(result.cusumAlarm)
    }

    func testCusumResetsAfterThreeCalmNights() throws {
        var history = calmHistory()
        history[3] = day(offset: 4, rhr: 90, hrv: 20, resp: 20, skin: 36)   // ein Ausreißer, danach drei ruhige Nächte
        let result = try XCTUnwrap(IllnessAssessment.evaluate(day: day(), history: history))
        XCTAssertFalse(result.cusumAlarm)
        XCTAssertEqual(result.level, .normal)
    }
}
