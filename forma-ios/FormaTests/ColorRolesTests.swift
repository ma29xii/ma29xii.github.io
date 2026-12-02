import SwiftUI
import XCTest
@testable import Forma

/// Farben-Rollen: Strain, Sleep und Recovery-Ampel in einer wählbaren Farbe, in App und Widgets gleich.
final class ColorRolesTests: XCTestCase {
    private func suite() throws -> (UserDefaults, () -> Void) {
        let name = "forma.test.colorroles.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        return (defaults, { defaults.removePersistentDomain(forName: name) })
    }

    private func roles(_ change: (inout ThemeOverrides) -> Void = { _ in }) -> ColorRoles {
        var overrides = ThemeOverrides()
        change(&overrides)
        return ColorRoles(overrides: overrides, theme: .standard)
    }

    // MARK: Auflösung

    func testDefaultsKeepBaseColors() {
        let roles = roles()
        XCTAssertEqual(roles.strainHex, 0x0093E7)
        XCTAssertEqual(roles.sleepHex, 0x8E8CFF)
        XCTAssertEqual(roles.recoveryPalette, .classic)
        XCTAssertEqual(roles.palette, .standard)
    }

    func testRecoveryThresholds() {
        let palette = RecoveryPalette.classic
        XCTAssertEqual(palette.hex(value: 100), 0x16EC06)
        XCTAssertEqual(palette.hex(value: 67), 0x16EC06)
        XCTAssertEqual(palette.hex(value: 66), 0xFFDE00)
        XCTAssertEqual(palette.hex(value: 34), 0xFFDE00)
        XCTAssertEqual(palette.hex(value: 33), 0xFF0026)
        XCTAssertEqual(palette.hex(value: 0), 0xFF0026)
        XCTAssertEqual([0, 1, 2].map(palette.hex(level:)), [0x16EC06, 0xFFDE00, 0xFF0026])
    }

    func testSchemesResolve() {
        XCTAssertEqual(roles { $0.recoveryScheme = .colorblind }.recoveryPalette, .colorblind)
        XCTAssertEqual(roles { $0.recoveryScheme = .mono; $0.accent = 0xFF3DAA }.recoveryPalette, .mono(0xFF3DAA))
        let custom = RecoveryPalette(high: 0x00E5FF, mid: 0xFFC93C, low: 0xFF3DAA)
        XCTAssertEqual(roles { $0.recoveryScheme = .custom; $0.recoveryCustom = custom }.recoveryPalette, custom)
        XCTAssertEqual(roles { $0.recoveryScheme = .custom }.recoveryPalette, .classic, "Eigene ohne Werte = Klassisch")
        XCTAssertEqual(roles { $0.recoveryCustom = custom }.recoveryPalette, .classic, "Werte ohne Wahl = Klassisch")
    }

    func testStrainChoiceReachesAppAndWidgets() {
        let roles = roles { $0.strain = 0x00E5FF; $0.recoveryScheme = .colorblind }
        XCTAssertEqual(ThemeOverrides.hex(of: roles.strain), 0x00E5FF)
        XCTAssertEqual(roles.palette.strain, 0x00E5FF)
        XCTAssertEqual(roles.palette.recovery, .colorblind)
    }

    func testTintForStrainAndSleepEqualsTheme() {
        XCTAssertEqual(DashboardRing.tint(kind: .strain, value: nil), Theme.strain)
        XCTAssertEqual(DashboardRing.tint(kind: .strain, value: 80), Theme.strain)
        XCTAssertEqual(DashboardRing.tint(kind: .sleep, value: 50), Theme.sleep)
        XCTAssertEqual(DashboardRing.tint(kind: .recovery, value: 80), Theme.recovery(80))
        XCTAssertEqual(DashboardRing.tint(kind: .recovery, value: nil), Theme.textSecondary)
    }

    // MARK: Ampel prüfen

    func testBuiltInSetsAreDistinguishable() {
        XCTAssertGreaterThanOrEqual(RecoveryPalette.classic.minimumDistance, ColorRoles.minimumStepDistance)
        XCTAssertGreaterThanOrEqual(RecoveryPalette.colorblind.minimumDistance, ColorRoles.minimumStepDistance)
        XCTAssertEqual(RecoveryPalette.mono(0x34D26B).minimumDistance, 0)
    }

    func testColorblindSetAvoidsRedAndGreen() {
        for hex in [RecoveryPalette.colorblind.high, RecoveryPalette.colorblind.mid, RecoveryPalette.colorblind.low] {
            let (red, green) = ((hex >> 16) & 0xFF, (hex >> 8) & 0xFF)
            XCTAssertFalse(green > red + 0x40 && green > 0xA0, "kein Grünton: \(String(format: "%06X", hex))")
        }
        XCTAssertNotEqual(RecoveryPalette.colorblind.high, RecoveryPalette.classic.high)
    }

    func testCustomRejectsOnlyNearlyEqualSteps() {
        XCTAssertTrue(ColorRoles.isAcceptable(RecoveryPalette(high: 0x00E5FF, mid: 0xFFC93C, low: 0xFF3DAA)))
        XCTAssertFalse(ColorRoles.isAcceptable(RecoveryPalette(high: 0x34D26B, mid: 0x34D26C, low: 0xFF0026)), "fast gleich")
        XCTAssertFalse(ColorRoles.isAcceptable(.mono(0x34D26B)))
        XCTAssertTrue(ColorRoles.isAcceptable(RecoveryPalette(high: 0x34D26B, mid: 0x5CD26B, low: 0xFF0026)), "genau an der Grenze")
    }

    func testLowContrastWarning() {
        let card = ThemeOverrides.hex(of: AppTheme.standard.card)
        XCTAssertFalse(ColorRoles.hasLowContrast(.classic, on: card))
        XCTAssertFalse(ColorRoles.hasLowContrast(.colorblind, on: card))
        XCTAssertTrue(ColorRoles.hasLowContrast(RecoveryPalette(high: 0x16EC06, mid: 0xFFDE00, low: 0x202226), on: card))
    }

    // MARK: Speichern

    func testRecoveryChoiceSurvivesNewStoreAndResetRemovesKeys() throws {
        let (defaults, cleanup) = try suite()
        defer { cleanup() }
        let custom = RecoveryPalette(high: 0x00E5FF, mid: 0xFFC93C, low: 0xFF3DAA)
        let store = ThemeStore(defaults: defaults)
        store.setColors { $0.recoveryScheme = .custom; $0.recoveryCustom = custom }

        let reloaded = ThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.overrides.recoveryScheme, .custom)
        XCTAssertEqual(reloaded.overrides.recoveryCustom, custom)
        XCTAssertEqual(reloaded.roles.recoveryPalette, custom)

        reloaded.resetColors()
        XCTAssertTrue(reloaded.overrides.isEmpty)
        XCTAssertNil(defaults.object(forKey: ThemeOverrides.recoverySchemeKey))
        for key in ThemeOverrides.recoveryCustomKeys { XCTAssertNil(defaults.object(forKey: key)) }
    }

    func testGarbageRecoveryValuesAreIgnored() throws {
        let (defaults, cleanup) = try suite()
        defer { cleanup() }
        defaults.set("regenbogen", forKey: ThemeOverrides.recoverySchemeKey)
        defaults.set(0x1_000_000, forKey: ThemeOverrides.recoveryCustomKeys[0])
        defaults.set(0xFFDE00, forKey: ThemeOverrides.recoveryCustomKeys[1])
        XCTAssertTrue(ThemeStore(defaults: defaults).overrides.isEmpty)
    }

    func testWidgetPaletteCarriesRecoveryAndOldFilesFallBack() throws {
        let (defaults, cleanup) = try suite()
        defer { cleanup() }
        let (group, cleanupGroup) = try suite()
        defer { cleanupGroup() }
        XCTAssertEqual(WidgetPalette.load(from: group).recovery, .classic, "alter Stand ohne Ampel")

        let store = ThemeStore(defaults: defaults, widgetDefaults: group)
        store.setColors { $0.recoveryScheme = .colorblind }
        XCTAssertEqual(WidgetPalette.load(from: group).recovery, .colorblind)
        store.resetColors()
        XCTAssertEqual(WidgetPalette.load(from: group), .standard)
    }
}
