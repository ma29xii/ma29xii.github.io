import SwiftUI

/// Farben-Rollen der App: accent, strain, sleep und die Recovery-Ampel, aufgelöst aus Design (`AppTheme`) und eigener Wahl (`ThemeOverrides`).
/// Einzige Quelle für diese Farben: `Theme`, `DashboardRing.tint` und die Widget-Palette lesen von hier.
struct ColorRoles: Equatable, Sendable {
    let overrides: ThemeOverrides
    let theme: AppTheme

    /// Aktueller Stand aus dem gemeinsamen Store. Wer es im `body` liest, zeichnet beim Wechsel neu.
    static var current: ColorRoles {
        let store = ThemeStore.shared
        return ColorRoles(overrides: store.overrides, theme: store.current)
    }

    var accentHex: UInt32 { overrides.accent ?? theme.accentHex }
    var strainHex: UInt32 { overrides.strain ?? ThemeOverrides.defaultStrain }
    var sleepHex: UInt32 { overrides.sleep ?? ThemeOverrides.defaultSleep }

    var accent: Color { overrides.accent.map { Color(hex: $0) } ?? theme.accent }
    var strain: Color { Color(hex: strainHex) }
    var sleep: Color { Color(hex: sleepHex) }

    /// Ampel des gewählten Satzes. Einfarbig nimmt die Akzentfarbe.
    var recoveryPalette: RecoveryPalette {
        switch overrides.recoveryScheme ?? .classic {
        case .classic: .classic
        case .colorblind: .colorblind
        case .mono: .mono(accentHex)
        case .custom: overrides.recoveryCustom ?? .classic
        }
    }

    /// Stufe 0 gut, 1 mittel, 2 niedrig.
    func recovery(level: Int) -> Color { Color(hex: recoveryPalette.hex(level: level)) }
    func recovery(value: Int) -> Color { Color(hex: recoveryPalette.hex(value: value)) }

    /// Fertig aufgelöster Stand für die Widgets.
    var palette: WidgetPalette {
        WidgetPalette(accent: accentHex, strain: strainHex, sleep: sleepHex, recovery: recoveryPalette)
    }

    // MARK: Eigene Ampel prüfen

    /// Darunter gelten zwei Stufen als fast gleich und werden abgelehnt (Abstand im sRGB-Würfel, 0…441).
    static let minimumStepDistance = 40.0
    /// Darunter ist eine Stufe auf der Karte schlecht zu sehen (nur Warnung, kein Verbot).
    static let minimumContrast = 3.0

    static func isAcceptable(_ palette: RecoveryPalette) -> Bool {
        palette.minimumDistance >= minimumStepDistance
    }

    /// Wahr, wenn mindestens eine Stufe auf `surface` (0xRRGGBB) unter `minimumContrast` liegt.
    static func hasLowContrast(_ palette: RecoveryPalette, on surface: UInt32) -> Bool {
        [palette.high, palette.mid, palette.low].contains { ThemeOverrides.contrast($0, surface) < minimumContrast }
    }
}
