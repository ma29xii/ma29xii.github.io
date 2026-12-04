import SwiftUI

/// „Körper-Wetter“: Der Tag wird wie ein Wetterbericht beschrieben und der Hintergrund
/// malt dasselbe als langsam fließender Farbverlauf (Apple-Weather-Gefühl, aber für den Körper).
/// Reine Logik + Ansicht, hängt an keinem bestehenden Typ. Eingaben sind Werte von 0 bis 100.
enum BodyWeather: String, CaseIterable, Sendable {
    case klar, heiter, wolkig, neblig, gewitter

    /// Mischt Erholung, Schlaf und Stress zu einem Wetter. Fehlende Werte zählen neutral (50).
    static func make(recovery: Double?, sleep: Double?, stress: Double?) -> BodyWeather {
        let r = clamp(recovery ?? 50), s = clamp(sleep ?? 50), st = clamp(stress ?? 50)
        let score = 0.5 * r + 0.3 * s + 0.2 * (100 - st)
        if st >= 75 && score < 55 { return .gewitter }
        switch score {
        case 80...: return .klar
        case 65..<80: return .heiter
        case 50..<65: return .wolkig
        default: return .neblig
        }
    }

    var titel: String {
        switch self {
        case .klar: "Klar"
        case .heiter: "Heiter"
        case .wolkig: "Wolkig"
        case .neblig: "Nebel"
        case .gewitter: "Gewitter"
        }
    }

    /// Ein Satz in Wetter-Sprache.
    var satz: String {
        switch self {
        case .klar: "Klare Sicht: Körper und Kopf sind bereit."
        case .heiter: "Heiter mit kleinen Wolken. Guter Tag für Training."
        case .wolkig: "Wolkig. Normaler Tag, nichts erzwingen."
        case .neblig: "Nebel am Morgen. Heute ruhig angehen."
        case .gewitter: "Gewitterlage: viel Anspannung. Erst runterkommen."
        }
    }

    var symbol: String {
        switch self {
        case .klar: "sun.max.fill"
        case .heiter: "cloud.sun.fill"
        case .wolkig: "cloud.fill"
        case .neblig: "cloud.fog.fill"
        case .gewitter: "cloud.bolt.fill"
        }
    }

    /// Neun Farben für das 3×3-Gitter (oben links bis unten rechts).
    var farben: [Color] {
        switch self {
        case .klar:
            [Color(red: 0.12, green: 0.45, blue: 0.85), Color(red: 0.20, green: 0.62, blue: 0.95), Color(red: 0.10, green: 0.40, blue: 0.80),
             Color(red: 0.25, green: 0.70, blue: 0.95), Color(red: 0.55, green: 0.85, blue: 0.98), Color(red: 0.20, green: 0.60, blue: 0.92),
             Color(red: 0.95, green: 0.78, blue: 0.45), Color(red: 0.98, green: 0.85, blue: 0.60), Color(red: 0.90, green: 0.70, blue: 0.40)]
        case .heiter:
            [Color(red: 0.18, green: 0.42, blue: 0.75), Color(red: 0.35, green: 0.60, blue: 0.88), Color(red: 0.20, green: 0.40, blue: 0.72),
             Color(red: 0.45, green: 0.66, blue: 0.88), Color(red: 0.80, green: 0.88, blue: 0.95), Color(red: 0.38, green: 0.58, blue: 0.82),
             Color(red: 0.60, green: 0.72, blue: 0.85), Color(red: 0.88, green: 0.82, blue: 0.70), Color(red: 0.55, green: 0.68, blue: 0.82)]
        case .wolkig:
            [Color(red: 0.30, green: 0.36, blue: 0.48), Color(red: 0.45, green: 0.52, blue: 0.62), Color(red: 0.28, green: 0.34, blue: 0.46),
             Color(red: 0.50, green: 0.56, blue: 0.65), Color(red: 0.68, green: 0.72, blue: 0.78), Color(red: 0.42, green: 0.48, blue: 0.58),
             Color(red: 0.40, green: 0.46, blue: 0.56), Color(red: 0.58, green: 0.62, blue: 0.70), Color(red: 0.36, green: 0.42, blue: 0.52)]
        case .neblig:
            [Color(red: 0.42, green: 0.45, blue: 0.50), Color(red: 0.62, green: 0.65, blue: 0.68), Color(red: 0.40, green: 0.43, blue: 0.48),
             Color(red: 0.66, green: 0.68, blue: 0.70), Color(red: 0.80, green: 0.81, blue: 0.82), Color(red: 0.58, green: 0.60, blue: 0.64),
             Color(red: 0.50, green: 0.53, blue: 0.57), Color(red: 0.70, green: 0.72, blue: 0.74), Color(red: 0.46, green: 0.49, blue: 0.53)]
        case .gewitter:
            [Color(red: 0.12, green: 0.10, blue: 0.22), Color(red: 0.28, green: 0.18, blue: 0.42), Color(red: 0.10, green: 0.09, blue: 0.20),
             Color(red: 0.30, green: 0.22, blue: 0.45), Color(red: 0.62, green: 0.40, blue: 0.70), Color(red: 0.22, green: 0.16, blue: 0.36),
             Color(red: 0.16, green: 0.12, blue: 0.28), Color(red: 0.36, green: 0.24, blue: 0.48), Color(red: 0.12, green: 0.10, blue: 0.22)]
        }
    }

    private static func clamp(_ v: Double) -> Double { min(max(v, 0), 100) }
}

/// Wandernde Kontrollpunkte des 3×3-Gitters. `t` in Sekunden. Äußere Punkte bleiben am Rand,
/// nur die inneren Punkte schwingen leicht: so entstehen keine Lücken. Rein und testbar.
enum BodyWeatherMesh {
    static func punkte(t: Double, amplitude: Float = 0.06) -> [SIMD2<Float>] {
        let a = Double(amplitude)
        func w(_ f: Double, _ p: Double) -> Float { Float(sin(t * f + p) * a) }
        return [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.5 + w(0.31, 0), 0.5 + w(0.27, 1.3)], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1]
        ]
    }
}

/// Wie der Hintergrund gezeichnet wird. Rein und testbar.
enum BodyWeatherMotion: Sendable, Equatable {
    case fliessend   // 10 fps
    case statisch    // ein Bild, keine Bewegung
    case aus         // gar nichts (Transparenz reduzieren)

    static let fps = 10.0

    static func modus(lowPower: Bool, reduceMotion: Bool, reduceTransparency: Bool) -> BodyWeatherMotion {
        if reduceTransparency { return .aus }
        return (lowPower || reduceMotion) ? .statisch : .fliessend
    }
}

/// Hintergrund: fließender Mesh-Verlauf. Steht still bei „Bewegung reduzieren“ und Stromsparmodus,
/// fehlt bei „Transparenz reduzieren“. Fließt mit 10 fps.
struct BodyWeatherBackground: View {
    let wetter: BodyWeather
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        // Im UI-Rundgang steht das Bild still: Dauer-Animationen halten XCUITest auf.
        let modus = BodyWeatherMotion.modus(lowPower: lowPower, reduceMotion: reduceMotion || FormaApp.isUITest,
                                            reduceTransparency: reduceTransparency)
        Group {
            if modus != .aus {
                TimelineView(.animation(minimumInterval: 1.0 / BodyWeatherMotion.fps, paused: modus == .statisch)) { context in
                    MeshGradient(
                        width: 3, height: 3,
                        points: BodyWeatherMesh.punkte(t: modus == .statisch ? 0 : context.date.timeIntervalSinceReferenceDate),
                        colors: wetter.farben
                    )
                }
                .animation(.smooth(duration: 1.2), value: wetter)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}

/// Glas-Karte „Körper-Wetter“, darf über dem Hintergrund oder auf Today liegen.
struct BodyWeatherCard: View {
    let wetter: BodyWeather

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: wetter.symbol)
                .font(.system(size: 34))
                .symbolRenderingMode(.multicolor)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 2) {
                Text("Körper-Wetter").font(.caption).foregroundStyle(.secondary)
                Text(wetter.titel).font(.title2.bold())
                Text(wetter.satz).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Körper-Wetter: \(wetter.titel). \(wetter.satz)")
    }
}

// MARK: - Herzschlag-Atmen

/// Rhythmus eines Herzschlags in Sekunden, auf ein ruhiges Maß begrenzt (40 bis 120 bpm).
enum LivePulse {
    static func periode(bpm: Double) -> Double { 60.0 / min(max(bpm, 40), 120) }
}

/// Lässt eine Fläche im Takt des echten Ruhepulses sanft atmen. Nichts anderes macht das.
struct LivePulseModifier: ViewModifier {
    let bpm: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var an = false

    func body(content: Content) -> some View {
        // Im Stromsparmodus pulsiert nichts (liest beim Aufbau; reicht, weil die Karte oft neu entsteht).
        let still = reduceMotion || FormaApp.isUITest || ProcessInfo.processInfo.isLowPowerModeEnabled
        content
            .scaleEffect(an && !still ? 1.035 : 1.0)
            .animation(still ? nil : .easeInOut(duration: LivePulse.periode(bpm: bpm) / 2).repeatForever(autoreverses: true), value: an)
            .task { an = true }
    }
}

extension View {
    /// Atmet im Takt von `bpm` (zum Beispiel dem Ruhepuls). Bei „Bewegung reduzieren“ still.
    func livePulse(bpm: Double) -> some View { modifier(LivePulseModifier(bpm: bpm)) }
}
