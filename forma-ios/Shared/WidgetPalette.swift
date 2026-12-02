import Foundation
import SwiftUI

/// Recovery-Ampel mit drei Stufen (gut ab 67, mittel ab 34). Wird von App und Widgets gelesen.
struct RecoveryPalette: Equatable, Sendable {
    var high: UInt32
    var mid: UInt32
    var low: UInt32

    static let classic = RecoveryPalette(high: 0x16EC06, mid: 0xFFDE00, low: 0xFF0026)
    /// Blau, Gelb, Orange: auch bei Rot-Grün-Schwäche trennbar.
    static let colorblind = RecoveryPalette(high: 0x4D8DFF, mid: 0xFFDE00, low: 0xFF6A00)

    static func mono(_ hex: UInt32) -> RecoveryPalette { RecoveryPalette(high: hex, mid: hex, low: hex) }

    /// Stufe 0 gut, 1 mittel, 2 niedrig (so zählen auch die Körpersignale).
    func hex(level: Int) -> UInt32 { level <= 0 ? high : level == 1 ? mid : low }

    func hex(value: Int) -> UInt32 { hex(level: value >= 67 ? 0 : value >= 34 ? 1 : 2) }

    /// Kleinster Abstand zweier Stufen im sRGB-Würfel (0…441). Bei einfarbig 0.
    var minimumDistance: Double {
        func distance(_ a: UInt32, _ b: UInt32) -> Double {
            func channel(_ hex: UInt32, _ shift: UInt32) -> Double { Double((hex >> shift) & 0xFF) }
            let parts = [16, 8, 0].map { channel(a, UInt32($0)) - channel(b, UInt32($0)) }
            return parts.map { $0 * $0 }.reduce(0, +).squareRoot()
        }
        return min(distance(high, mid), distance(mid, low), distance(high, low))
    }
}

/// Auswahl der Recovery-Ampel im Profil.
enum RecoveryScheme: String, CaseIterable, Sendable {
    case classic, colorblind, mono, custom

    var title: String {
        switch self {
        case .classic: "Klassisch"
        case .colorblind: "Farbenblind"
        case .mono: "Einfarbig"
        case .custom: "Eigene"
        }
    }
}

/// Farben, die die App für die Widgets freigibt (App Group): Akzent des Designs, die zwei Ringfarben und die Recovery-Ampel.
/// Die App schreibt hier den fertig aufgelösten Stand (Design plus eigene Wahl), das Widget liest nur.
struct WidgetPalette: Equatable, Sendable {
    var accent: UInt32
    var strain: UInt32
    var sleep: UInt32
    var recovery: RecoveryPalette = .classic

    /// Werte des Standard-Designs, solange nichts veröffentlicht wurde.
    static let standard = WidgetPalette(accent: 0x34D26B, strain: 0x0093E7, sleep: 0x8E8CFF)

    static let accentKey = "forma.widget.accent"
    static let strainKey = "forma.widget.strain"
    static let sleepKey = "forma.widget.sleep"
    static let recoveryKeys = ["forma.widget.recovery.high", "forma.widget.recovery.mid", "forma.widget.recovery.low"]

    static var groupDefaults: UserDefaults? { UserDefaults(suiteName: WidgetSnapshotStore.groupID) }

    static func load(from defaults: UserDefaults? = groupDefaults) -> WidgetPalette {
        guard let defaults else { return .standard }
        func value(_ key: String, _ fallback: UInt32) -> UInt32 {
            guard let number = defaults.object(forKey: key) as? Int, (0...0xFFFFFF).contains(number) else { return fallback }
            return UInt32(number)
        }
        return WidgetPalette(accent: value(Self.accentKey, standard.accent),
                             strain: value(Self.strainKey, standard.strain),
                             sleep: value(Self.sleepKey, standard.sleep),
                             recovery: RecoveryPalette(high: value(Self.recoveryKeys[0], RecoveryPalette.classic.high),
                                                       mid: value(Self.recoveryKeys[1], RecoveryPalette.classic.mid),
                                                       low: value(Self.recoveryKeys[2], RecoveryPalette.classic.low)))
    }

    func save(to defaults: UserDefaults?) {
        guard let defaults else { return }
        defaults.set(Int(accent), forKey: Self.accentKey)
        defaults.set(Int(strain), forKey: Self.strainKey)
        defaults.set(Int(sleep), forKey: Self.sleepKey)
        for (key, value) in zip(Self.recoveryKeys, [recovery.high, recovery.mid, recovery.low]) {
            defaults.set(Int(value), forKey: key)
        }
    }

    var accentColor: Color { Color(sharedHex: accent) }
    var strainColor: Color { Color(sharedHex: strain) }
    var sleepColor: Color { Color(sharedHex: sleep) }
    func recoveryColor(value: Int) -> Color { Color(sharedHex: recovery.hex(value: value)) }
    func recoveryColor(level: Int) -> Color { Color(sharedHex: recovery.hex(level: level)) }
}

extension Color {
    /// sRGB aus 0xRRGGBB, auch im Widget-Target (dort gibt es das Theme der App nicht).
    init(sharedHex hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}
