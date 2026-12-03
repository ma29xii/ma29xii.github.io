import XCTest
@testable import Forma

final class CoachKeyTests: XCTestCase {
    func testCleanedAcceptsOnlyVisibleAscii() {
        XCTAssertEqual(CoachKeyStore.cleaned("  sk-abc123 \n"), "sk-abc123")
        XCTAssertNil(CoachKeyStore.cleaned(""))
        XCTAssertNil(CoachKeyStore.cleaned("sk abc"))
        XCTAssertNil(CoachKeyStore.cleaned("sk-äbc"))
        XCTAssertNil(CoachKeyStore.cleaned(String(repeating: "a", count: 2049)))
    }

    func testTestRequestsCarryTheKeyInTheRightHeader() {
        let anthropic = CoachKeyStore.testRequest(.anthropic, key: "k1")
        XCTAssertEqual(anthropic.value(forHTTPHeaderField: "x-api-key"), "k1")
        XCTAssertEqual(anthropic.httpMethod, "GET")
        let openAI = CoachKeyStore.testRequest(.openAI, key: "k2")
        XCTAssertEqual(openAI.value(forHTTPHeaderField: "Authorization"), "Bearer k2")
    }

    func testOnlyStatus200CountsAsConnected() async {
        let ok = await CoachKeyStore.test(.anthropic, key: "k") { _ in 200 }
        let denied = await CoachKeyStore.test(.anthropic, key: "k") { _ in 401 }
        let offline = await CoachKeyStore.test(.openAI, key: "k") { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertTrue(ok)
        XCTAssertFalse(denied)
        XCTAssertFalse(offline)
    }
}
