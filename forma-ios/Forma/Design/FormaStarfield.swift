import SwiftUI

/// Ein Stern des Hintergrunds. Alle Werte sind fest, das Funkeln entsteht allein aus der Zeit.
struct FormaStar: Equatable, Sendable {
    /// Lage im Bild, 0…1.
    var x: Double
    var y: Double
    /// Radius in pt.
    var radius: Double
    /// Grunddeckkraft, immer unter 35 %.
    var opacity: Double
    var phase: Double
    /// Dauer eines Funkelns in Sekunden.
    var period: Double
    /// Tiefe 0,3…1: tiefere Sterne wandern bei Neigung weniger.
    var depth: Double
}

/// Sternenhimmel hinter allen Bildschirmen: wenige, kaum sichtbare Sterne mit dezentem Funkeln und minimalem Parallax.
/// Reine Rechnung hier, Zeichnen in `FormaStarfieldLayer`. Keine eigenen Sterne in Bildschirmen: `ScreenBackground` hängt die Ebene ein.
enum FormaStarfield {
    static let enabledKey = "forma.starfield"
    static let count = 56
    static let maxOpacity = 0.30
    /// Größter Versatz bei voller Neigung in pt (unter 6).
    static let maxShift = 5.0
    static let framesPerSecond = 15.0
    static let stars = makeStars(count: count, seed: 0xF0A1)

    /// Gleiche Zahl, gleiche Sterne: kleine, feste Zufallsfolge statt `random()`.
    static func makeStars(count: Int, seed: UInt64) -> [FormaStar] {
        var state = seed
        func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53)
        }
        return (0..<count).map { _ in
            let depth = 0.3 + 0.7 * next()
            return FormaStar(x: next(), y: next(), radius: 0.5 + 0.7 * depth,
                             opacity: 0.08 + (maxOpacity - 0.08) * next(),
                             phase: 2 * .pi * next(), period: 3 + 4 * next(), depth: depth)
        }
    }

    /// Deckkraft zur Zeit `time` (Sekunden). Funkeln zwischen 40 und 100 % der Grunddeckkraft, ohne Zustand.
    static func opacity(of star: FormaStar, at time: Double) -> Double {
        star.opacity * (0.7 + 0.3 * sin(2 * .pi * time / star.period + star.phase))
    }

    /// Versatz bei Neigung `tilt`. Sterne wandern gegen die Neigung; nie mehr als `maxShift`.
    static func shift(tilt: Tilt, depth: Double) -> CGSize {
        func axis(_ value: Double) -> Double { -min(max(value, -1), 1) * maxShift * min(max(depth, 0), 1) }
        return CGSize(width: axis(tilt.x), height: axis(tilt.y))
    }

    /// Ob der Himmel sich bewegt (Funkeln, Neigung). Sonst steht er still oder fehlt ganz (`enabled == false`).
    /// Aus bei „Bewegung reduzieren“, Stromsparmodus, Hintergrund und wenn der Bildschirm nicht sichtbar ist.
    static func isAnimating(enabled: Bool, reduceMotion: Bool, lowPower: Bool, sceneActive: Bool, visible: Bool) -> Bool {
        enabled && !reduceMotion && !lowPower && sceneActive && visible
    }
}

/// Eine gemeinsame Neige-Quelle für alle Bildschirme: ein `CMMotionManager`, der nur läuft, solange jemand ihn braucht.
@MainActor
final class FormaTiltHub {
    static let shared = FormaTiltHub()

    private let motion: OrbMotion
    /// Anzahl der Nutzer, die gerade Neigung brauchen.
    private(set) var users = 0

    init(source: TiltSource = DeviceTiltSource()) {
        motion = OrbMotion(source: source)
    }

    func acquire() {
        users += 1
        if users == 1 { motion.setActive(true) }
    }

    func release() {
        guard users > 0 else { return }
        users -= 1
        if users == 0 { motion.setActive(false) }
    }

    func offset(at date: Date) -> Tilt { motion.offset(at: date) }
}

/// Zeichnet den Sternenhimmel. Nur in `ScreenBackground` einhängen.
struct FormaStarfieldLayer: View {
    @AppStorage(FormaStarfield.enabledKey) private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var visible = false
    @State private var holdsTilt = false

    private var isMoving: Bool {
        // UI-Tests und Bildschirmfotos zeigen einen ruhigen, festen Himmel.
        FormaStarfield.isAnimating(enabled: enabled && !FormaApp.isUITest, reduceMotion: reduceMotion,
                                   lowPower: lowPower, sceneActive: scenePhase == .active, visible: visible)
    }

    var body: some View {
        let moving = isMoving
        Group {
            if enabled {
                TimelineView(.animation(minimumInterval: 1 / FormaStarfield.framesPerSecond, paused: !moving)) { timeline in
                    let tilt = moving ? MainActor.assumeIsolated { FormaTiltHub.shared.offset(at: timeline.date) } : Tilt()
                    let time = moving ? timeline.date.timeIntervalSinceReferenceDate : 0
                    Canvas { context, size in
                        for star in FormaStarfield.stars {
                            let shift = FormaStarfield.shift(tilt: tilt, depth: star.depth)
                            let center = CGPoint(x: star.x * size.width + shift.width, y: star.y * size.height + shift.height)
                            let rect = CGRect(x: center.x - star.radius, y: center.y - star.radius,
                                              width: star.radius * 2, height: star.radius * 2)
                            context.fill(Path(ellipseIn: rect),
                                         with: .color(.white.opacity(FormaStarfield.opacity(of: star, at: time))))
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onAppear { visible = true }
        .onDisappear { visible = false; setTilt(false) }
        .onChange(of: moving, initial: true) { _, now in setTilt(now) }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func setTilt(_ on: Bool) {
        guard on != holdsTilt else { return }
        holdsTilt = on
        if on { FormaTiltHub.shared.acquire() } else { FormaTiltHub.shared.release() }
    }
}

/// Zeile „Sterne“ für Profil → Darstellung (Schalter, Standard an).
struct FormaStarfieldSetting: View {
    @AppStorage(FormaStarfield.enabledKey) private var enabled = true

    var body: some View {
        Toggle("Sterne", isOn: $enabled)
            .frame(minHeight: 44)
            .accessibilityIdentifier("settings.starfield")
    }
}
