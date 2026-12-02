import SwiftUI
import XCTest
@testable import Forma

final class FreeColorTests: XCTestCase {
    private func makeDefaults() throws -> UserDefaults {
        let name = "FreeColorTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return defaults
    }

    func testHexOfSRGBColorRoundTrips() {
        for hex: UInt32 in [0x123456, 0xFF00AA, 0x00FF7F, 0x808080] {
            XCTAssertEqual(ThemeOverrides.hex(of: Color(hex: hex)), hex)
        }
    }

    func testHexOfDisplayP3AndGrayColorsIsNotBlack() {
        XCTAssertNotEqual(ThemeOverrides.hex(of: Color(.displayP3, red: 0.2, green: 0.8, blue: 0.4)), 0)
        XCTAssertEqual(ThemeOverrides.hex(of: Color(white: 1)), 0xFFFFFF)
        XCTAssertNotEqual(ThemeOverrides.hex(of: Color(white: 0.5)), 0)
    }

    func testAnyFreeColorAppliesToRolesAndSurvivesRestart() throws {
        let defaults = try makeDefaults()
        let store = ThemeStore(defaults: defaults)
        let picked = ThemeOverrides.hex(of: Color(.displayP3, red: 0.9, green: 0.1, blue: 0.5))
        XCTAssertFalse(ThemeOverrides.palette.contains(picked))
        for role in [SettingsColorRole.accent, .strain, .sleep] {
            store.setColors { role.apply(picked, to: &$0) }
            XCTAssertEqual(role.selected(store.roles), picked)
        }
        let reloaded = ThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.roles.accentHex, picked)
        XCTAssertEqual(reloaded.roles.strainHex, picked)
        XCTAssertEqual(reloaded.roles.sleepHex, picked)
    }
}
