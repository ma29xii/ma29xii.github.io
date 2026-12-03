import XCTest
@testable import Forma

final class JournalEffectTests: XCTestCase {
    private var calendar: Calendar { .forma }
    private let start = Calendar.forma.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))

    private func days(count: Int, hr: (Int) -> Double) -> [DayMetrics] {
        (0..<count).map { i in
            let date = start.adding(days: i)
            var day = DayMetrics(date: date, civilDay: CivilDay(date, in: calendar))
            day.restingHR = hr(i)
            return day
        }
    }

    func testTooFewTaggedNightsGivesNil() {
        let list = days(count: 20) { _ in 55 }
        XCTAssertNil(JournalEffect.evaluate(days: list, taggedDays: [start, start.adding(days: 1)], calendar: calendar))
    }

    func testHigherRestingHRAfterTaggedDays() {
        let tagged = Set([2, 5, 8, 11].map { start.adding(days: $0) })
        // Nacht nach Tag d steht unter d + 1.
        let nights = Set(tagged.map { calendar.startOfDay(for: $0.adding(days: 1)) })
        let list = days(count: 20) { i in nights.contains(self.start.adding(days: i)) ? 60 : 55 }
        let result = JournalEffect.evaluate(days: list, taggedDays: tagged, calendar: calendar)
        XCTAssertEqual(result?.restingHRDelta ?? 0, 5, accuracy: 0.001)
        XCTAssertEqual(result?.taggedNights, 4)
    }

    func testToggleAndRoundTrip() {
        var entries = JournalStore.toggled(.sauna, on: start, in: [:], calendar: calendar)
        XCTAssertEqual(JournalStore.days(with: .sauna, in: entries, calendar: calendar), [start])
        entries = JournalStore.toggled(.sauna, on: start, in: entries, calendar: calendar)
        XCTAssertTrue(entries.isEmpty)
    }

    func testStoreRoundTripAndCorruptFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("journal-\(UUID().uuidString).json")
        let store = JournalStore(url: url)
        let entries = JournalStore.toggled(.stress, on: start, in: [:], calendar: calendar)
        XCTAssertTrue(store.save(entries))
        XCTAssertEqual(store.load(), entries)
        try Data("kaputt".utf8).write(to: url)
        XCTAssertTrue(store.load().isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.appendingPathExtension("corrupt").path))
    }

    func testLateCaffeineDays() {
        let late = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: start)!
        let early = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: start.adding(days: 1))!
        let result = JournalEffect.lateCaffeineDays([(late, 95), (early, 95)], calendar: calendar)
        XCTAssertEqual(result, [start])
    }
}
