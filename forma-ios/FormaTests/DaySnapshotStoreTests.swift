import XCTest
@testable import Forma

final class DaySnapshotStoreTests: XCTestCase {
    private func tempStore() -> (DaySnapshotStore, URL) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("snap-\(UUID().uuidString).json")
        return (DaySnapshotStore(url: url), url)
    }

    func testMissingFileIsNotAnIssue() {
        let (store, _) = tempStore()
        let loaded = store.load()
        XCTAssertTrue(loaded.snapshots.isEmpty)
        XCTAssertNil(loaded.issue)
    }

    func testRoundTrip() {
        let (store, url) = tempStore()
        defer { try? FileManager.default.removeItem(at: url) }
        let value = ["2026-12-01": DaySnapshot(sleepScore: 80, recovery: 70, strain: 40)]
        XCTAssertTrue(store.save(value))
        XCTAssertEqual(store.load().snapshots, value)
    }

    func testCorruptFileIsKeptAsideAndReported() throws {
        let (store, url) = tempStore()
        let aside = url.appendingPathExtension("corrupt")
        defer { try? FileManager.default.removeItem(at: url); try? FileManager.default.removeItem(at: aside) }
        try Data("kaputt".utf8).write(to: url)
        let loaded = store.load()
        XCTAssertTrue(loaded.snapshots.isEmpty)
        XCTAssertNotNil(loaded.issue)
        XCTAssertTrue(FileManager.default.fileExists(atPath: aside.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}
