import SwiftUI

/// Klein A: ein Ring, eine Zahl, ein Wort.
struct SmallRingVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(spacing: 8) {
            VCaption(text: "Recovery", theme: theme)
            ZStack {
                VRing(fraction: Double(day.recovery ?? 0) / 100, tint: theme.recovery(day.recovery), track: theme.track, line: 11)
                Text(day.recovery.map(String.init) ?? "–").font(.v(40)).monospacedDigit()
            }
            Text(day.recoveryWord).font(.v(14)).foregroundStyle(theme.recovery(day.recovery))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Klein B: drei Ringe ineinander, darunter die drei Zahlen.
struct SmallTripleVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(spacing: 8) {
            VRings(day: day, theme: theme, line: 9, gap: 3)
            HStack(spacing: 0) {
                value(day.recovery, tint: theme.recovery(day.recovery))
                value(day.sleep, tint: theme.sleep)
                value(day.strain, tint: theme.strain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func value(_ number: Int?, tint: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(tint).frame(width: 6, height: 6)
            Text(number.map(String.init) ?? "–").font(.v(15)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}

/// Klein C: die Bettzeit als Hauptsache, die letzte Nacht darunter.
struct SmallBedVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { VCaption(text: "Bettzeit", theme: theme) } icon: {
                Image(systemName: "moon.stars.fill").font(.v(12)).foregroundStyle(theme.sleep)
            }
            Spacer(minLength: 0)
            Text(day.bedtimeText).font(.v(42)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(day.untilBedText).font(.v(14)).foregroundStyle(theme.muted).lineLimit(1)
            Spacer(minLength: 6)
            HStack {
                Text("Letzte Nacht").font(.v(11, .medium)).foregroundStyle(theme.muted)
                Spacer(minLength: 4)
                Text("\(day.sleepText) Std").font(.v(12)).monospacedDigit()
            }
            .lineLimit(1)
            VBar(fraction: day.sleepFraction, tint: theme.sleep, track: theme.track)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
