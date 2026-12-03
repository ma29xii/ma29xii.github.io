import XCTest
@testable import Forma

final class HealthImportTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    private func day(_ text: String) -> Date { HealthImport.date(text, calendar: calendar) ?? .distantPast }

    /// Fester „Jetzt“-Zeitpunkt: Die Werte müssen im erlaubten Zeitfenster liegen, unabhängig vom Datum des Testlaufs.
    private var noon: Date { day("2026-12-03T12:00:00Z") }
    private func parse(_ text: String) -> HealthImport.Parsed { HealthImport.parse(text, calendar: calendar, now: noon) }

    func testOutOfRangeValuesAreRejected() {
        let text = """
        Ruhepuls;2026-12-03T06:00:00Z;2026-12-03T06:00:00Z;4
        Ruhepuls;2026-12-03T07:00:00Z;2026-12-03T07:00:00Z;300
        HRV;2026-12-03T03:00:00Z;2026-12-03T03:00:00Z;0
        Ruhepuls;2026-12-03T08:00:00Z;2026-12-03T08:00:00Z;55
        """
        let parsed = parse(text)
        XCTAssertEqual(parsed.report.accepted, 1)
        XCTAssertEqual(parsed.report.rejected, 3)
        XCTAssertEqual(parsed.days.first?.restingHR, 55)
    }

    func testValuesOutsideTheTimeWindowAreRejected() {
        let text = """
        Schritte;2030-01-01T08:00:00Z;2030-01-01T09:00:00Z;1000
        Schritte;2020-01-01T08:00:00Z;2020-01-01T09:00:00Z;1000
        Schritte;2026-12-03T08:00:00Z;2026-12-03T09:00:00Z;1000
        """
        let parsed = parse(text)
        XCTAssertEqual(parsed.report.accepted, 1)
        XCTAssertEqual(parsed.report.rejected, 2)
    }

    func testLineLimitCapsTheWork() {
        let line = "Schritte;2026-12-03T08:00:00Z;2026-12-03T09:00:00Z;"
        let text = (0..<(HealthImport.lineLimit + 5)).map { line + "\($0)" }.joined(separator: "\n")
        let parsed = parse(text)
        XCTAssertEqual(parsed.report.accepted, HealthImport.lineLimit)
        XCTAssertEqual(parsed.report.rejected, 5)
    }

    func testSleepLongerThanADayIsRejected() {
        let parsed = parse("Schlaf;2026-12-01T00:00:00Z;2026-12-03T06:00:00Z;Kern")
        XCTAssertEqual(parsed.report.accepted, 0)
        XCTAssertEqual(parsed.report.rejected, 1)
    }

    func testStepsSumPerDayAndDuplicateLinesCountOnce() {
        let text = """
        Schritte;2026-12-03T08:00:00Z;2026-12-03T09:00:00Z;1200
        Schritte;2026-12-03T09:00:00Z;2026-12-03T10:00:00Z;800
        Schritte;2026-12-03T09:00:00Z;2026-12-03T10:00:00Z;800
        """
        let parsed = parse(text)
        XCTAssertEqual(parsed.days.count, 1)
        XCTAssertEqual(parsed.days.first?.steps, 2000)
        XCTAssertEqual(parsed.report.accepted, 2)
    }

    func testNumbersGermanAndEnglish() {
        XCTAssertEqual(HealthImport.number("75,4 kg"), 75.4)
        XCTAssertEqual(HealthImport.number("1.234,5"), 1234.5)
        XCTAssertEqual(HealthImport.number("1,234.5"), 1234.5)
        XCTAssertEqual(HealthImport.number("4.210", wholeNumber: true), 4210)
        XCTAssertEqual(HealthImport.number("4.21"), 4.21)
        XCTAssertNil(HealthImport.number("kein Wert"))
    }

    func testHeartValuesAverageAndSpo2Fraction() {
        let text = """
        Ruhepuls;2026-12-03T06:00:00Z;2026-12-03T06:00:00Z;50
        Ruhepuls;2026-12-03T07:00:00Z;2026-12-03T07:00:00Z;54
        HRV;2026-12-03T03:00:00Z;2026-12-03T03:00:00Z;60,5
        Sauerstoff;2026-12-03T03:00:00Z;2026-12-03T03:00:00Z;0,97
        """
        let result = parse(text).days.first
        XCTAssertEqual(result?.restingHR, 52)
        XCTAssertEqual(result?.hrv, 60.5)
        XCTAssertEqual(result?.spo2 ?? 0, 97, accuracy: 0.001)
    }

    func testSleepBelongsToTheDayItEndsAndIgnoresInBed() {
        let text = """
        Schlaf;2026-12-02T22:30:00Z;2026-12-02T23:30:00Z;Im Bett
        Schlaf;2026-12-02T23:00:00Z;2026-12-03T03:00:00Z;Kern
        Schlaf;2026-12-03T03:00:00Z;2026-12-03T04:00:00Z;Tief
        Schlaf;2026-12-03T04:00:00Z;2026-12-03T06:30:00Z;REM
        """
        let parsed = parse(text)
        XCTAssertEqual(parsed.days.count, 1)
        let night = parsed.days.first?.sleep
        XCTAssertEqual(parsed.days.first?.date, day("2026-12-03"))
        XCTAssertEqual(night?.asleep ?? 0, 7.5 * 3600, accuracy: 1)
        XCTAssertEqual(night?.hasStages, true)
        XCTAssertEqual(parsed.report.accepted, 3)
    }

    func testWeightKeepsLatestOfTheDayAndRejectsImplausible() {
        let text = """
        Gewicht;2026-12-03T06:00:00Z;2026-12-03T06:00:00Z;80,2
        Gewicht;2026-12-03T20:00:00Z;2026-12-03T20:00:00Z;79,8
        Gewicht;2026-12-03T21:00:00Z;2026-12-03T21:00:00Z;7
        """
        let parsed = parse(text)
        XCTAssertEqual(parsed.weights.map(\.kg), [79.8])
        XCTAssertEqual(parsed.report.rejected, 1)
    }

    func testUnknownLinesAreRejectedNotCrashing() {
        let parsed = parse("Quatsch\nSchritte;kein Datum;x;5\n\nGewicht;2026-12-03;2026-12-03;70")
        XCTAssertEqual(parsed.report.accepted, 1)
        XCTAssertEqual(parsed.report.rejected, 2)
        XCTAssertTrue(parse("").report.isEmpty)
    }

    func testWorkoutLine() {
        let parsed = parse("Training;2026-12-03T17:00:00Z;2026-12-03T18:00:00Z;Krafttraining;320")
        let workout = parsed.days.first?.workouts.first
        XCTAssertEqual(workout?.name, "Krafttraining")
        XCTAssertEqual(workout?.duration, 3600)
        XCTAssertEqual(workout?.energy, 320)
    }

    func testMergeKeepsLargerSumReplacesMeansAndKeepsSessionsOnce() {
        let date = day("2026-12-03")
        let start = date.addingTimeInterval(17 * 3600)
        let workout = WorkoutSummary(name: "Training", start: start, duration: 3600, energy: nil)
        let old = DayMetrics(date: date, restingHR: 50, steps: 9000, workouts: [workout])
        let again = WorkoutSummary(name: "Krafttraining", start: start.addingTimeInterval(60), duration: 3540, energy: 300)
        let new = DayMetrics(date: date, restingHR: 55, steps: 4000, workouts: [again])
        let merged = HealthImport.merge([old], [new])
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].steps, 9000)
        XCTAssertEqual(merged[0].restingHR, 55)
        XCTAssertEqual(merged[0].workouts.count, 1)
    }

    func testStoreRoundTripAndRepeatedRunDoesNotDouble() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("health-import-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = HealthImportStore(url: url)
        let text = "Schritte;2026-12-03T08:00:00Z;2026-12-03T09:00:00Z;1200"
        let now = day("2026-12-03T12:00:00Z")
        let first = store.importText(text, calendar: calendar, now: now)
        XCTAssertTrue(first.saved)
        let second = store.importText(text, calendar: calendar, now: now)
        XCTAssertEqual(second.stored.days.first?.steps, 1200)
        XCTAssertEqual(store.load().lastCount, 1)
        XCTAssertNotNil(store.load().lastImport)
    }

    func testNothingRecognizedIsNotSaved() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("health-import-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let outcome = HealthImportStore(url: url).importText("nur Text", calendar: calendar, now: .now)
        XCTAssertFalse(outcome.saved)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testCorruptFileIsMovedAside() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("health-import-\(UUID().uuidString).json")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: url.appendingPathExtension("corrupt"))
        }
        try Data("kaputt".utf8).write(to: url)
        XCTAssertTrue(HealthImportStore(url: url).load().days.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.appendingPathExtension("corrupt").path))
    }
}
