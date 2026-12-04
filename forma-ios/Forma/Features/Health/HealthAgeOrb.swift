import SwiftUI

/// Farbwelt des Partikelkreises: grün = jünger, warm = älter, Graphit ohne Wert.
enum OrbMood: Equatable, Sendable {
    case younger, older, even, none

    init(difference: Double?) {
        guard let difference else {
            self = .none
            return
        }
        if abs(difference) < 0.05 {
            self = .even
        } else {
            self = difference < 0 ? .younger : .older
        }
    }

    /// Rand (hell), Mitte des Verlaufs, Tiefe (fast schwarz).
    var rim: Color {
        switch self {
        case .younger: Color(hex: 0xA4FFE1)
        case .older: Color(hex: 0xFFC27A)
        case .even: Color(hex: 0xCFE9DF)
        case .none: Color(hex: 0x8E9196)
        }
    }

    var mid: Color {
        switch self {
        case .younger: Color(hex: 0x10E4A4)
        case .older: Color(hex: 0xE0703C)
        case .even: Color(hex: 0x5E8F80)
        case .none: Color(hex: 0x45484C)
        }
    }

    var deep: Color {
        switch self {
        case .younger: Color(hex: 0x0B614C)
        case .older: Color(hex: 0x2A1208)
        case .even: Color(hex: 0x111C18)
        case .none: Color(hex: 0x141517)
        }
    }
}

/// Partikelfeld mit heller Außenkante und ruhiger Mitte für die Zahl.
struct AgeOrb: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Startet sichtbar: sonst zeichnet das erste Bild die ruhende Pose und springt dann in die Bewegung.
    @State private var isVisible = true
    /// Gemeinsamer Sensor mit dem Sternenfeld: nur ein `CMMotionManager` in der App.
    @State private var holdsTilt = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    let mood: OrbMood

    var body: some View {
        // Im UI-Rundgang steht der Orb still: Dauer-Animationen halten die App „beschäftigt“ und XCUITest wartet ewig.
        let still = reduceMotion || FormaApp.isUITest
        let paused = still || scenePhase != .active || !isVisible
        let tilting = !paused && !lowPower
        let mood = mood
        // Energiesparmodus: halbe Bildrate und keine Neigung (Sensor aus).
        TimelineView(.animation(minimumInterval: lowPower ? 1.0 / 15 : 1.0 / 30, paused: paused)) { tick in
            let tilt = tilting ? MainActor.assumeIsolated { FormaTiltHub.shared.offset(at: tick.date) } : Tilt()
            // Beim Pausieren bleibt die letzte Pose stehen; nur „Bewegung reduzieren“ zeigt die ruhige Grundpose.
            // Früher sprang die Kugel beim Weg- und Zurückscrollen zwischen Bewegung und Grundpose.
            let time = still ? 0 : tick.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                Self.draw(in: context, size: size, mood: mood, tilt: tilt, time: time, live: !still)
            }
        }
        .onChange(of: tilting, initial: true) { setTilt(tilting) }
        .onDisappear { setTilt(false) }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        // Pausiert erst, wenn fast nichts mehr zu sehen ist (die Kugel ist dann längst ausgeblendet).
        .onScrollVisibilityChange(threshold: 0.02) { isVisible = $0 }
        .accessibilityHidden(true)
    }

    private func setTilt(_ on: Bool) {
        guard on != holdsTilt else { return }
        holdsTilt = on
        if on { FormaTiltHub.shared.acquire() } else { FormaTiltHub.shared.release() }
    }

    private enum Depth: Int, CaseIterable {
        case inner, middle, edge

        init(radius: Double) {
            if radius < 0.69 { self = .inner }
            else if radius < 0.89 { self = .middle }
            else { self = .edge }
        }

        /// Anteil des Radius, um den die Schicht bei voller Neigung wandert (innen am weitesten).
        var parallax: Double {
            switch self {
            case .inner: 0.05
            case .middle: 0.03
            case .edge: 0.012
            }
        }

        /// Wie stark die Schicht atmet.
        var breathing: Double {
            switch self {
            case .inner: 0.012
            case .middle: 0.007
            case .edge: 0.003
            }
        }

        /// Umlaufgeschwindigkeit in rad/s. Innen schneller, gegenläufig: der Schwarm schert langsam gegeneinander.
        var spin: Double {
            switch self {
            case .inner: 0.14
            case .middle: -0.08
            case .edge: 0.04
            }
        }

        /// Versatz der Eigenbewegung, damit die Schichten nie im Gleichschritt laufen.
        var phase: Double { Double(rawValue) * 2.1 }
    }

    /// Ruhige Eigenbewegung ohne Handy: zwei langsame, unabhängige Schwingungen (ca. 13 s und 17 s).
    private static func drift(at time: Double, phase: Double) -> Tilt {
        Tilt(x: 0.5 * sin(time / 13 * 2 * .pi + phase), y: 0.5 * cos(time / 17 * 2 * .pi + phase * 1.7))
    }

    /// Wenige helle Partikel funkeln einzeln. Position, Takt und Phase stehen fest, nur die Helligkeit läuft.
    private struct Sparkle {
        let x: CGFloat
        let y: CGFloat
        let rate: Double
        let phase: Double
    }

    private static let sparkles: [[Sparkle]] = {
        var result = Array(repeating: [Sparkle](), count: Depth.allCases.count)
        for (index, particle) in particles.enumerated() where particle.tone == 4 && index % 7 == 0 {
            let depth = Depth(radius: particle.radius).rawValue
            guard result[depth].count < 20 else { continue }
            let radius = referenceRadius * CGFloat(particle.radius)
            result[depth].append(Sparkle(x: radius * CGFloat(cos(particle.angle)),
                                         y: radius * CGFloat(sin(particle.angle)),
                                         rate: 0.9 + Double(index % 5) * 0.35, phase: Double(index) * 1.37))
        }
        return result
    }()

    /// Ruhiges Atmen, -1...1, ein Zug alle neun Sekunden.
    private static func breathCycle(at time: Double) -> Double {
        sin(time / 9 * 2 * .pi)
    }

    struct Particle: Sendable {
        let angle: Double
        let radius: Double
        let size: Double
        let tone: Int
    }

    nonisolated static let particles: [Particle] = {
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        return (0..<3200).map { _ in
            let angle = random() * 2 * .pi
            let depth = pow(random(), 2.5)
            let ridge = sin(angle * 5 + depth * 20) * 0.016 + cos(angle * 11 - depth * 12) * 0.011
            let radius = min(0.99, 0.976 - depth * 0.51 + ridge)
            let light = random() * 0.62 + radius * 0.45 + sin(angle + 0.45) * 0.085
            let tone = min(4, max(0, Int(light * 4)))
            let size = 0.48 + pow(random(), 2.6) * (tone >= 3 ? 2.05 : 1.38)
            return Particle(angle: angle, radius: radius, size: size, tone: tone)
        }
    }()

    private static let referenceRadius: CGFloat = 135
    /// Die Pfade werden einmal aufgebaut. Pro Bild wandern nur die drei Schichten gegeneinander.
    private static let particlePaths: [[Path]] = {
        var paths = Array(repeating: Array(repeating: Path(), count: 5), count: Depth.allCases.count)
        for particle in particles {
            let depth = Depth(radius: particle.radius)
            let radius = referenceRadius * CGFloat(particle.radius)
            let x = radius * CGFloat(cos(particle.angle))
            let y = radius * CGFloat(sin(particle.angle))
            let diameter = CGFloat(particle.size)
            paths[depth.rawValue][particle.tone].addEllipse(
                in: CGRect(x: x - diameter / 2, y: y - diameter / 2, width: diameter, height: diameter)
            )
        }
        return paths
    }()

    private static func draw(in context: GraphicsContext, size: CGSize, mood: OrbMood, tilt: Tilt, time: Double, live: Bool) {
        let breath = live ? Self.breathCycle(at: time) : 0
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2 - 3
        guard outer > 0 else { return }
        let disk = Path(ellipseIn: CGRect(x: center.x - outer, y: center.y - outer, width: outer * 2, height: outer * 2))
        context.fill(disk, with: .radialGradient(
            Gradient(stops: [
                .init(color: .black.opacity(0.28), location: 0),
                .init(color: .black.opacity(0.12), location: 0.47),
                .init(color: mood.deep.opacity(0.23), location: 0.83),
                .init(color: mood.deep.opacity(0.10), location: 1)
            ]),
            center: center, startRadius: 0, endRadius: outer))

        let colors = [
            mood.deep.opacity(0.36), mood.mid.opacity(0.26), mood.mid.opacity(0.58),
            mood.mid.opacity(0.88), mood.rim
        ]
        for depth in Depth.allCases {
            let scale = outer / referenceRadius * (1 + depth.breathing * breath)
            let shift = outer * depth.parallax
            // Eigenbewegung (Drift) plus Neigung; statisch bei „Bewegung reduzieren“.
            let ambient = live ? drift(at: time, phase: depth.phase) : Tilt()
            let offsetX = tilt.x + ambient.x
            let offsetY = tilt.y + ambient.y
            var layer = context
            layer.translateBy(x: center.x + shift * offsetX, y: center.y + shift * offsetY)
            // Leichte Verformung: der Kreis streckt sich minimal in Neigungsrichtung.
            layer.scaleBy(x: scale * (1 + 0.012 * abs(tilt.x)), y: scale * (1 + 0.012 * abs(tilt.y)))
            // Umlauf: jede Schicht dreht sich mit eigener Geschwindigkeit, die Kante am langsamsten.
            layer.rotate(by: .radians(live ? depth.spin * time : 0))
            let paths = particlePaths[depth.rawValue]
            for index in paths.indices where !paths[index].isEmpty {
                // Die helleren Töne pulsieren leicht, jeder Ton und jede Schicht mit eigenem Takt.
                layer.opacity = live && index >= 2 ? 0.82 + 0.18 * sin(time * 0.8 + depth.phase + Double(index) * 1.3) : 1
                layer.fill(paths[index], with: .color(colors[index]))
            }
            guard live else { continue }
            layer.opacity = 1
            layer.blendMode = .plusLighter
            let dot = 2.2 / scale
            for sparkle in sparkles[depth.rawValue] {
                let glow = max(0, sin(time * sparkle.rate + sparkle.phase))
                guard glow > 0.05 else { continue }
                layer.fill(Path(ellipseIn: CGRect(x: sparkle.x - dot / 2, y: sparkle.y - dot / 2, width: dot, height: dot)),
                           with: .color(mood.rim.opacity(0.9 * glow * glow * glow)))
            }
        }

        // Lichtreflex wandert gegen die Neigung über die Scheibe.
        var glow = context
        glow.clip(to: disk)
        glow.blendMode = .plusLighter
        let spot = CGPoint(x: center.x - tilt.x * outer * 0.3, y: center.y - tilt.y * outer * 0.3 - outer * 0.2)
        glow.fill(disk, with: .radialGradient(
            Gradient(colors: [mood.rim.opacity(0.16), mood.rim.opacity(0)]),
            center: spot, startRadius: 0, endRadius: outer * 0.7))
    }
}

/// Titel der Navigationsleiste: „Health“ blendet weich in die kleine Kugel mit Zahl über, sobald der große Kreis
/// weggescrollt ist. Beide Ansichten bleiben immer da; nur Deckkraft, Größe und Schärfe ändern sich (kein Poppen).
struct HealthAgeBarTitle: View {
    let result: BodyAge.Result
    let collapsed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Text("Health")
                .font(.headline)
                .opacity(collapsed ? 0 : 1)
                .accessibilityHidden(collapsed)
            HealthAgeMini(result: result)
                .opacity(collapsed ? 1 : 0)
                .scaleEffect(collapsed || reduceMotion ? 1 : 0.6)
                .blur(radius: collapsed || reduceMotion ? 0 : 4)
                .accessibilityHidden(!collapsed)
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.4), value: collapsed)
    }
}

/// Kleine Kugel und Zahl in der Navigationsleiste, wenn der große Kreis weggescrollt ist.
struct HealthAgeMini: View {
    let result: BodyAge.Result

    var body: some View {
        let mood = OrbMood(difference: result.difference)
        HStack(spacing: Space.s2) {
            Circle()
                .fill(RadialGradient(colors: [mood.rim, mood.mid, mood.deep], center: .topLeading,
                                     startRadius: 0, endRadius: 22))
                .frame(width: 20, height: 20)
            Text(BodyAgeText.age(result))
                .font(.formaCaptionStrong.monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Health Age")
        .accessibilityValue(BodyAgeText.spokenAge(result))
    }
}
