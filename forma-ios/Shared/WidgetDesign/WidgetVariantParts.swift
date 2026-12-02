import SwiftUI

/// Farben der Widget-Varianten. Alle Rollenfarben kommen aus `WidgetPalette` (dem aufgelösten `ColorRoles` der App),
/// hier stehen nur Tinte, Grund und Glas.
struct WidgetVariantTheme: Sendable {
    var palette: WidgetPalette = .standard
    var scheme: ColorScheme
    /// Sperrbildschirm: alles in Tinte, Ringe nur durch die Stärke unterscheidbar.
    var mono = false

    var isDark: Bool { scheme == .dark }
    var ink: Color { isDark ? .white : Color(sharedHex: 0x15171A) }
    var muted: Color { ink.opacity(0.6) }
    var track: Color { ink.opacity(0.12) }
    var base: Color { isDark ? Color(sharedHex: 0x0D0E0F) : Color(sharedHex: 0xF3F4F6) }
    var accent: Color { mono ? ink : palette.accentColor }
    var strain: Color { mono ? ink.opacity(0.45) : palette.strainColor }
    var sleep: Color { mono ? ink.opacity(0.7) : palette.sleepColor }

    func recovery(_ value: Int?) -> Color {
        if mono { return ink }
        return value.map(palette.recoveryColor(value:)) ?? muted
    }

    /// Grund mit einem weichen Hauch der Tagesfarbe oben rechts.
    func background(tint: Color? = nil) -> some View {
        ZStack {
            base
            RadialGradient(colors: [(tint ?? accent).opacity(isDark ? 0.22 : 0.16), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 230)
        }
    }
}

extension Font {
    static func v(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// Glasfläche: helle Füllung, oben beleuchtete Kante. Echtes Material rendert nicht in Schnappschüssen.
    func vGlass(_ theme: WidgetVariantTheme, radius: CGFloat = 16) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(theme.isDark ? 0.07 : 0.68))
                .shadow(color: .black.opacity(theme.isDark ? 0 : 0.06), radius: 6, y: 2)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(theme.isDark ? 0.22 : 0.9), .white.opacity(0.02)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
                }
        }
    }
}

struct VCaption: View {
    let text: String
    let theme: WidgetVariantTheme

    var body: some View {
        Text(text)
            .font(.v(11))
            .tracking(0.9)
            .textCase(.uppercase)
            .foregroundStyle(theme.muted)
            .lineLimit(1)
    }
}

/// Ring mit runden Enden; `fraction` 0…1.
struct VRing: View {
    let fraction: Double
    let tint: Color
    let track: Color
    var line: CGFloat = 8

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: line)
            if fraction > 0 {
                Circle()
                    .trim(from: 0, to: CGFloat(min(1, fraction)))
                    .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(line / 2)
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Recovery außen, Schlaf in der Mitte, Strain innen.
struct VRings: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme
    var line: CGFloat = 9
    var gap: CGFloat = 4

    var body: some View {
        ZStack {
            VRing(fraction: Double(day.recovery ?? 0) / 100, tint: theme.recovery(day.recovery), track: theme.track, line: line)
            VRing(fraction: Double(day.sleep ?? 0) / 100, tint: theme.sleep, track: theme.track, line: line)
                .padding(line + gap)
            VRing(fraction: Double(day.strain ?? 0) / 100, tint: theme.strain, track: theme.track, line: line)
                .padding(2 * (line + gap))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct VBar: View {
    let fraction: Double
    let tint: Color
    let track: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                if fraction > 0 {
                    Capsule().fill(tint).frame(width: max(height, geometry.size.width * CGFloat(min(1, fraction))))
                }
            }
        }
        .frame(height: height)
    }
}

/// Zeile aus Punkt, Name und Wert für die Tagesstatus-Varianten.
struct VStatRow: View {
    let title: String
    let value: String
    let tint: Color
    let theme: WidgetVariantTheme

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(tint).frame(width: 8, height: 8)
            Text(title).font(.v(13, .medium)).foregroundStyle(theme.muted)
            Spacer(minLength: 4)
            Text(value).font(.v(17)).monospacedDigit()
        }
        .lineLimit(1)
    }
}
