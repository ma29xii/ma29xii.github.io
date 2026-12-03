import XCTest
@testable import Forma

final class NapStoreTests: XCTestCase {
    private func makeDefaults() throws -> (UserDefaults, String) {
        let name = "NapStoreTests." + UUID().uuidString
        return (try XCTUnwrap(UserDefaults(suiteName: name)), name)
    }

    func testSetStoresRemovesAndCaps() throws {
        let (defaults, name) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let day = Calendar.forma.startOfDay(for: .now)
        XCTAssertEqual(NapStore.set(30 * 60, on: day, in: defaults)[NapStore.stamp(day)], 1800)
        XCTAssertEqual(NapStore.load(in: defaults)[NapStore.stamp(day)], 1800)
        XCTAssertEqual(NapStore.set(10 * 3600, on: day, in: defaults)[NapStore.stamp(day)], 6 * 3600)
        XCTAssertTrue(NapStore.set(nil, on: day, in: defaults).isEmpty)
    }

    func testOldEntriesAreDropped() throws {
        let (defaults, name) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let old = Calendar.forma.startOfDay(for: .now).adding(days: -90)
        _ = NapStore.set(1200, on: old, in: defaults)
        let all = NapStore.set(1200, on: Calendar.forma.startOfDay(for: .now), in: defaults)
        XCTAssertNil(all[NapStore.stamp(old)])
        XCTAssertEqual(all.count, 1)
    }
}
