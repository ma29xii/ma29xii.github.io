import SwiftUI

/// Die lebendige Kugel des Coach: eine Glaskugel in Forma-Grün, in der weiche Formen treiben.
/// Ruhig im Leerlauf, mit der Stimme größer beim Zuhören, schneller und warm beim Denken, pulsierend beim Sprechen.
/// Mit „Bewegung reduzieren“ steht sie still und zeigt den Zustand nur durch Größe und Farbe.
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
    @State private var clock = CoachOrbClock()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { timeline in
            let frame = clock.advance(to: timeline.date, state: state, level: level, snap: reduceMotion,
                                      lastWordAt: lastWordAt, reactedAt: reactedAt)
            Canvas { context, canvasSize in
                Self.draw(&context, canvasSize, frame, rim: rim)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: Zeichnen

    private static func draw(_ context: inout GraphicsContext, _ size: CGSize, _ frame: CoachOrbClock.Frame, rim: Color?) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        // Der Körper nimmt 60 % ein, der Rest gehört dem Schein.
        let radius = min(size.width, size.height) / 2 * 0.6 * (1 + 0.05 * frame.energy)
        let green = Theme.younger.mix(with: Theme.warning, by: frame.warmth)
        let blue = Theme.strain.mix(with: Theme.sleep, by: frame.warmth * 0.5)

        // Schein
        let glowRadius = radius * 1.6
        context.fill(
            Path(ellipseIn: circle(center, glowRadius)),
            with: .radialGradient(
                Gradient(colors: [green.opacity(0.18 + 0.3 * frame.energy), .clear]),
                center: center, startRadius: radius * 0.7, endRadius: glowRadius))

        // Körper, alles Weitere liegt innerhalb der Kugel
        let body = Path(ellipseIn: circle(center, radius))
        var inner = context
        inner.clip(to: body)
        let lit = CGPoint(x: center.x - radius * 0.3, y: center.y - radius * 0.35)
        inner.fill(
            body,
            with: .radialGradient(
                Gradient(colors: [green.opacity(0.95), green.mix(with: .black, by: 0.6)]),
                center: lit, startRadius: 0, endRadius: radius * 1.45))

        // Treibende Formen
        var blobs = inner
        blobs.addFilter(.blur(radius: radius * 0.14))
        blobs.blendMode = .plusLighter
        for index in 0..<3 {
            let i = Double(index)
            let drift = radius * (0.12 + 0.3 * frame.energy)
            let origin = CGPoint(
                x: center.x + cos(frame.phase * 0.8 + i * 2.1) * drift,
                y: center.y + sin(frame.phase * 0.6 + i * 1.7) * drift)
            let tint = index == 1 ? blue : green.mix(with: .white, by: 0.25)
            blobs.fill(
                blob(center: origin, radius: radius * 0.72, amplitude: 0.08 + 0.22 * frame.energy,
                     lobes: 3 + index, phase: frame.phase * (1 + 0.3 * i) + i * 2),
                with: .radialGradient(
                    Gradient(colors: [tint.opacity(0.55), .clear]),
                    center: origin, startRadius: 0, endRadius: radius * 0.8))
        }

        // Glanz und Rand
        inner.fill(
            Path(ellipseIn: CGRect(x: center.x - radius * 0.62, y: center.y - radius * 0.86,
                                   width: radius * 0.8, height: radius * 0.46)),
            with: .linearGradient(Gradient(colors: [.white.opacity(0.28), .clear]),
                                  startPoint: CGPoint(x: center.x - radius * 0.4, y: center.y - radius * 0.86),
                                  endPoint: CGPoint(x: center.x - radius * 0.2, y: center.y - radius * 0.4)))
        context.stroke(body, with: .color((rim ?? .white).opacity(rim == nil ? 0.14 : 0.55)), lineWidth: rim == nil ? 1 : 2)
        if let progress = frame.reaction {
            let ring = Path(ellipseIn: circle(center, radius * (1 + 0.55 * progress)))
            context.stroke(ring, with: .color(green.opacity(0.6 * (1 - progress))), lineWidth: 2)
        }
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    /// Eine weiche, wellige Fläche: ein Kreis, dessen Rand mit `lobes` Wellen schwingt.
    private static func blob(center: CGPoint, radius: CGFloat, amplitude: Double, lobes: Int, phase: Double) -> Path {
        var path = Path()
        let steps = 48
        for step in 0...steps {
            let angle = Double(step) / Double(steps) * 2 * .pi
            let wave = amplitude * sin(Double(lobes) * angle + phase) + amplitude * 0.5 * sin(Double(lobes + 2) * angle - phase * 1.3)
            let r = radius * (1 + wave)
            let point = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}
