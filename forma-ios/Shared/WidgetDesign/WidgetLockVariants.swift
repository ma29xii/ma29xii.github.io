import SwiftUI

// Sperrbildschirm: einfarbig (das System färbt die Widgets ein), deshalb mit `WidgetVariantTheme.mono`.

/// Rund A: Recovery als Ring mit Zahl.
struct LockRingVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        ZStack {
            VRing(fraction: Double(day.recovery ?? 0) / 100, tint: theme.ink, track: theme.track, line: 6)
            VStack(spacing: -1) {
                Text(day.recovery.map(String.init) ?? "–").font(.v(22, .bold)).monospacedDigit()
                Text("REC").font(.v(8)).foregroundStyle(theme.muted)
            }
        }
        .padding(4)
    }
}

/// Rund B: die drei Ringe ineinander.
struct LockTripleVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VRings(day: day, theme: theme, line: 5, gap: 2).padding(5)
    }
}

/// Rund C: Kalorien-Rest als Ring.
struct LockFoodVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        ZStack {
            VRing(fraction: 1 - day.kcalFraction, tint: theme.ink, track: theme.track, line: 6)
            VStack(spacing: 0) {
                Image(systemName: "fork.knife").font(.system(size: 10))
                Text(day.kcalLeftText).font(.v(13, .bold)).monospacedDigit().minimumScaleFactor(0.6)
            }
            .lineLimit(1)
            .padding(9)
        }
        .padding(4)
    }
}

/// Rechteckig A: drei Balken.
struct LockBarsVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(spacing: 6) {
            row("REC", day.recovery)
            row("SLP", day.sleep)
            row("STR", day.strain)
        }
        .padding(.horizontal, 4)
    }

    private func row(_ title: String, _ value: Int?) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.v(10)).foregroundStyle(theme.muted).frame(width: 26, alignment: .leading)
            VBar(fraction: Double(value ?? 0) / 100, tint: theme.ink, track: theme.track, height: 6)
            Text(value.map(String.init) ?? "–").font(.v(13, .bold)).monospacedDigit().frame(width: 26, alignment: .trailing)
        }
    }
}

/// Rechteckig B: die Coach-Zeile.
struct LockCoachVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label("Coach", systemImage: "sparkle").font(.v(11)).foregroundStyle(theme.muted)
            Text(day.coach ?? "Noch keine Einschätzung").font(.v(13, .medium)).lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

/// Rechteckig C: Abend – Bettzeit, Essen übrig, Wasser.
struct LockEveningVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("Bett \(day.bedtimeText)", systemImage: "moon.stars.fill").font(.v(14, .bold)).monospacedDigit()
                Spacer(minLength: 4)
                Text(day.untilBedText).font(.v(10, .medium)).foregroundStyle(theme.muted)
            }
            Text("\(day.kcalLeftText) kcal übrig").font(.v(12, .medium)).foregroundStyle(theme.muted)
            VBar(fraction: day.waterFraction, tint: theme.ink, track: theme.track, height: 5)
            Text("Wasser \(day.waterText) von \(day.waterGoalText)").font(.v(10, .medium)).foregroundStyle(theme.muted)
        }
        .lineLimit(1)
        .padding(.horizontal, 4)
    }
}
