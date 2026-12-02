import SwiftUI

/// Mittel A: Tagesstatus mit drei Ringen und der Coach-Zeile.
struct MediumStatusVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                VRings(day: day, theme: theme, line: 8, gap: 3).frame(width: 92, height: 92)
                VStack(spacing: 7) {
                    VStatRow(title: "Recovery", value: day.recovery.map(String.init) ?? "–",
                             tint: theme.recovery(day.recovery), theme: theme)
                    VStatRow(title: "Schlaf", value: day.sleep.map(String.init) ?? "–", tint: theme.sleep, theme: theme)
                    VStatRow(title: "Strain", value: day.strain.map(String.init) ?? "–", tint: theme.strain, theme: theme)
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "sparkle").font(.v(12)).foregroundStyle(theme.accent)
                Text(day.coach ?? "Noch keine Einschätzung").font(.v(12, .medium)).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 38)
            .vGlass(theme, radius: 12)
        }
    }
}

/// Mittel B: Essen und Wasser nebeneinander als zwei Glasflächen.
struct MediumFoodVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        HStack(spacing: 10) {
            tile {
                VCaption(text: "Essen", theme: theme)
                Spacer(minLength: 0)
                Text(day.kcalLeftText).font(.v(32)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text("kcal übrig").font(.v(12, .medium)).foregroundStyle(theme.muted)
                VBar(fraction: day.kcalFraction, tint: theme.accent, track: theme.track)
            }
            tile {
                VCaption(text: "Wasser", theme: theme)
                Spacer(minLength: 0)
                Text(day.waterText).font(.v(32)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text("von \(day.waterGoalText)").font(.v(12, .medium)).foregroundStyle(theme.muted)
                drops
            }
        }
    }

    private func tile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .vGlass(theme)
    }

    /// Acht Tropfen, so viele gefüllt wie das Tagesziel erreicht ist.
    private var drops: some View {
        let filled = Int((day.waterFraction * 8).rounded())
        return HStack(spacing: 3) {
            ForEach(0..<8, id: \.self) { index in
                Image(systemName: "drop.fill").font(.system(size: 11))
                    .foregroundStyle(index < filled ? theme.strain : theme.track)
            }
        }
        .frame(height: 6)
    }
}

/// Mittel C: Stimmung mit fünf Tasten. Im echten Widget wird jede Taste ein `Button(intent:)`.
struct MediumMoodVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    private static let moods: [(symbol: String, title: String)] = [
        ("cloud.rain.fill", "Schwer"), ("cloud.fill", "Müde"), ("cloud.sun.fill", "Okay"),
        ("sun.min.fill", "Gut"), ("sun.max.fill", "Stark")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                VCaption(text: "Stimmung", theme: theme)
                Text("Wie fühlst du dich?").font(.v(20)).lineLimit(1)
            }
            HStack(spacing: 8) {
                ForEach(Array(Self.moods.enumerated()), id: \.offset) { index, mood in
                    let selected = day.mood == index + 1
                    VStack(spacing: 5) {
                        Image(systemName: mood.symbol).font(.system(size: 20))
                            .foregroundStyle(selected ? theme.base : theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selected ? theme.accent : theme.ink.opacity(theme.isDark ? 0.09 : 0.06))
                            }
                        Text(mood.title).font(.v(10, .medium)).foregroundStyle(theme.muted).lineLimit(1)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
