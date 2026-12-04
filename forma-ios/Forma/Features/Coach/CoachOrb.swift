import SwiftUI

/// Wie die Kugel aussieht. Standard ist die Partikelkugel; per Halten auf der Kugel wählbar.
enum CoachOrbStyle: String, CaseIterable, Identifiable {
    case particles, aurora

    static let key = "forma.coach.orbStyle"
    var id: String { rawValue }
    var title: String { self == .particles ? "Partikel" : "Aurora" }
}

/// Die lebendige Kugel des Coach. Zustände sind an Form und Bewegung zu erkennen, nicht nur an der Farbe:
/// ruhig = klein, dunkel, langsam. Zuhören = Ring, der der Stimme folgt. Denken = warm, schnell, Kreisbahn.
/// Sprechen = pulsiert mit jedem Wort, Wellen vom Rand. Mit „Bewegung reduzieren“ steht sie still.
/// Im Hintergrund und bei gesperrtem Bildschirm zeichnet sie nicht (Akku).
struct CoachOrb: View {
    let state: CoachCallState
    var level: Double = 0
    var size: CGFloat = 160
    /// Letztes gesprochenes Wort (Impuls) und letzte Reaktion (Ring vom Rand).
    var lastWordAt: Date?
    var reactedAt: Date?
    /// Farbe des Randglühens, heute die Recovery-Farbe. Ohne Angabe ein weißer Hauch.
    var rim: Color?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(CoachOrbStyle.key) private var style = CoachOrbStyle.particles
    @State private var clock = CoachOrbClock()

    var body: some View {
        // Ruhig reichen 20 Bilder, aktiv 60, im Stromsparmodus höchstens 30.
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let interval = state == .off ? 1.0 / 20 : (lowPower ? 1.0 / 30 : 1.0 / 60)
        TimelineView(.animation(minimumInterval: interval, paused: reduceMotion || scenePhase != .active)) { timeline in
            let frame = clock.advance(to: timeline.date, state: state, level: level, snap: reduceMotion,
                                      lastWordAt: lastWordAt, reactedAt: reactedAt)
            Canvas { context, canvasSize in
                switch style {
                case .particles: Self.drawParticles(&context, canvasSize, frame, state: state, rim: rim)
                case .aurora: Self.drawAurora(&context, canvasSize, frame, state: state, rim: rim)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: Partikelkugel

    private static let pointCount = 260
    /// Gleichmäßig auf der Kugel verteilt (Fibonacci-Spirale).
    private static let points: [SIMD3<Double>] = (0..<pointCount).map { index in
        let y = 1 - 2 * (Double(index) + 0.5) / Double(pointCount)
        let ring = (1 - y * y).squareRoot()
        let angle = Double(index) * 2.399963229728653
        return SIMD3(cos(angle) * ring, y, sin(angle) * ring)
    }

    private static func drawParticles(_ context: inout GraphicsContext, _ size: CGSize, _ frame: CoachOrbClock.Frame,
                                      state: CoachCallState, rim: Color?) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 * 0.58 * (1 + 0.07 * frame.energy)
        let tint = Theme.younger.mix(with: Theme.warning, by: frame.warmth)
        let calm = state == .off ? 0.55 : 1.0

        context.fill(
            Path(ellipseIn: circle(center, radius * 1.75)),
            with: .radialGradient(Gradient(colors: [tint.opacity((0.08 + 0.3 * frame.energy) * calm), .clear]),
                                  center: center, startRadius: radius * 0.2, endRadius: radius * 1.75))

        // Drehen und leicht kippen, dann auf den Bildschirm legen.
        let yaw = frame.phase * 0.5
        let (sinY, cosY) = (sin(yaw), cos(yaw))
        let (sinT, cosT) = (sin(0.35), cos(0.35))
        let amplitude = 0.03 + 0.14 * frame.energy
        var buckets = [Path](repeating: Path(), count: 4)
        let dot = radius * 0.03
        for point in points {
            let wobble = amplitude * sin(point.x * 3.1 + frame.phase * 1.6) * cos(point.y * 2.7 - frame.phase * 1.1)
            let ripple = 0.06 * frame.energy * sin(point.y * 7 - frame.phase * 3)
            let scale = 1 + wobble + ripple
            let x1 = point.x * cosY + point.z * sinY
            let z1 = -point.x * sinY + point.z * cosY
            let y2 = point.y * cosT - z1 * sinT
            let z2 = point.y * sinT + z1 * cosT
            let depth = min(3, Int((z2 + 1) / 2 * 4))
            let r = dot * (0.55 + 0.25 * Double(depth))
            let at = CGPoint(x: center.x + x1 * scale * radius, y: center.y + y2 * scale * radius)
            buckets[depth].addEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
        }
        var layer = context
        layer.blendMode = .plusLighter
        for (depth, path) in buckets.enumerated() {
            let near = Double(depth) / 3
            layer.fill(path, with: .color(tint.mix(with: .white, by: 0.2 * near).opacity((0.22 + 0.2 * Double(depth)) * calm)))
        }

        // Zuhören: ein Ring, der mit der Stimme atmet.
        if state == .listening {
            let ring = Path(ellipseIn: circle(center, radius * (1.18 + 0.18 * frame.energy)))
            context.stroke(ring, with: .color(tint.opacity(0.25 + 0.5 * frame.energy)), lineWidth: 1 + 2.5 * frame.energy)
        }
        // Denken: drei Funken auf einer Kreisbahn.
        if frame.warmth > 0.05 {
            for spark in 0..<3 {
                let angle = frame.phase * 2.2 + Double(spark) * 2 * .pi / 3
                let at = CGPoint(x: center.x + cos(angle) * radius * 1.35, y: center.y + sin(angle) * radius * 0.5)
                let r = radius * 0.05
                layer.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
                           with: .color(Theme.warning.opacity(0.9 * frame.warmth)))
            }
        }
        rimAndReaction(&context, center: center, radius: radius, tint: tint, frame: frame, rim: rim)
    }

    // MARK: Aurora

    private static func drawAurora(_ context: inout GraphicsContext, _ size: CGSize, _ frame: CoachOrbClock.Frame,
                                   state: CoachCallState, rim: Color?) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 * 0.6 * (1 + 0.06 * frame.energy)
        let green = Theme.younger.mix(with: Theme.warning, by: frame.warmth)
        let blue = Theme.strain.mix(with: Theme.sleep, by: frame.warmth * 0.5)
        let calm = state == .off ? 0.6 : 1.0

        context.fill(
            Path(ellipseIn: circle(center, radius * 1.7)),
            with: .radialGradient(Gradient(colors: [green.opacity((0.1 + 0.3 * frame.energy) * calm), .clear]),
                                  center: center, startRadius: radius * 0.6, endRadius: radius * 1.7))

        let body = Path(ellipseIn: circle(center, radius))
        var inner = context
        inner.clip(to: body)
        inner.fill(body, with: .color(green.mix(with: .black, by: 0.88)))

        // Fließende Bänder: große, weiche Flächen, die sich über die Kugel schieben.
        var bands = inner
        bands.addFilter(.blur(radius: radius * 0.18))
        bands.blendMode = .plusLighter
        for index in 0..<4 {
            let i = Double(index)
            let travel = radius * (0.25 + 0.45 * frame.energy)
            let origin = CGPoint(x: center.x + cos(frame.phase * 0.7 + i * 1.6) * travel,
                                 y: center.y + sin(frame.phase * 0.9 + i * 2.3) * travel)
            let tint = index.isMultiple(of: 2) ? green : blue
            bands.fill(Path(ellipseIn: circle(origin, radius * (0.55 + 0.1 * i / 3))),
                       with: .radialGradient(Gradient(colors: [tint.opacity((0.35 + 0.4 * frame.energy) * calm), .clear]),
                                             center: origin, startRadius: 0, endRadius: radius * 0.7))
        }

        // Rand: ein heller Saum, beim Denken läuft ein Bogen herum.
        inner.fill(body, with: .radialGradient(Gradient(colors: [.clear, green.opacity(0.55)]),
                                               center: center, startRadius: radius * 0.72, endRadius: radius))
        if frame.warmth > 0.05 {
            let sweep = Gradient(stops: [.init(color: .clear, location: 0), .init(color: Theme.warning.opacity(0.8 * frame.warmth), location: 0.18),
                                         .init(color: .clear, location: 0.3)])
            context.stroke(body, with: .conicGradient(sweep, center: center, angle: .radians(frame.phase * 2.2)), lineWidth: 3)
        }
        // Zuhören: der Saum wird mit der Stimme dicker.
        if state == .listening {
            context.stroke(body, with: .color(green.opacity(0.3 + 0.6 * frame.energy)), lineWidth: 1 + 4 * frame.energy)
        }
        rimAndReaction(&context, center: center, radius: radius, tint: green, frame: frame, rim: rim)
    }

    // MARK: Gemeinsam

    /// Randglühen (Recovery-Farbe) und der Ring „reagiert“, der nach einer Äußerung vom Rand ausläuft.
    private static func rimAndReaction(_ context: inout GraphicsContext, center: CGPoint, radius: CGFloat, tint: Color,
                                       frame: CoachOrbClock.Frame, rim: Color?) {
        if let rim {
            context.stroke(Path(ellipseIn: circle(center, radius * 1.02)), with: .color(rim.opacity(0.5)), lineWidth: 1.5)
        }
        if let progress = frame.reaction {
            context.stroke(Path(ellipseIn: circle(center, radius * (1 + 0.55 * progress))),
                           with: .color(tint.opacity(0.6 * (1 - progress))), lineWidth: 2)
        }
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }
}

/// Halten auf der Kugel öffnet die Wahl des Aussehens.
private struct CoachOrbStyleMenu: ViewModifier {
    @AppStorage(CoachOrbStyle.key) private var style = CoachOrbStyle.particles

    func body(content: Content) -> some View {
        content.contextMenu {
            Picker("Kugel", selection: $style) {
                ForEach(CoachOrbStyle.allCases) { Text($0.title).tag($0) }
            }
        }
    }
}

extension View {
    func coachOrbStyleMenu() -> some View { modifier(CoachOrbStyleMenu()) }
}
