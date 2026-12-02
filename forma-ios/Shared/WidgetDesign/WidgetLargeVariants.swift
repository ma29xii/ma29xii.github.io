import SwiftUI

/// Groß A: das ganze Tagesbild, von oben nach unten nach Wichtigkeit.
struct LargeOverviewVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                VRings(day: day, theme: theme, line: 9, gap: 3).frame(width: 100, height: 100)
                VStack(alignment: .leading, spacing: 6) {
                    Text(day.recoveryWord).font(.v(26)).foregroundStyle(theme.recovery(day.recovery))
                    VStatRow(title: "Schlaf", value: day.sleep.map(String.init) ?? "–", tint: theme.sleep, theme: theme)
                    VStatRow(title: "Strain", value: day.strain.map(String.init) ?? "–", tint: theme.strain, theme: theme)
                }
            }
            HStack(spacing: 10) {
                tile(title: "Essen", value: day.kcalLeftText, unit: "kcal übrig", fraction: day.kcalFraction, tint: theme.accent)
                tile(title: "Wasser", value: day.waterText, unit: "von \(day.waterGoalText)", fraction: day.waterFraction, tint: theme.strain)
            }
            HStack(spacing: 10) {
                Image(systemName: "moon.stars.fill").font(.v(16)).foregroundStyle(theme.sleep)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Bettzeit \(day.bedtimeText)").font(.v(15)).monospacedDigit()
                    Text(day.untilBedText).font(.v(12, .medium)).foregroundStyle(theme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 46)
            .vGlass(theme, radius: 14)
            HStack(spacing: 8) {
                Image(systemName: "sparkle").font(.v(12)).foregroundStyle(theme.accent)
                Text(day.coach ?? "Noch keine Einschätzung").font(.v(13, .medium)).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func tile(title: String, value: String, unit: String, fraction: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            VCaption(text: title, theme: theme)
            Text(value).font(.v(26)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(unit).font(.v(11, .medium)).foregroundStyle(theme.muted)
            VBar(fraction: fraction, tint: tint, track: theme.track, height: 5)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vGlass(theme, radius: 14)
    }
}

/// Groß B: Muskelerholung als Balken und das heutige Training.
struct LargeMusclesVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                VCaption(text: "Muskelerholung", theme: theme)
                Text(summary).font(.v(20)).lineLimit(1).minimumScaleFactor(0.7)
            }
            VStack(spacing: 9) {
                ForEach(day.muscles, id: \.name) { muscle in
                    HStack(spacing: 10) {
                        Text(muscle.name).font(.v(13, .medium)).frame(width: 78, alignment: .leading)
                        VBar(fraction: muscle.fraction, tint: muscle.fraction >= 0.67 ? theme.accent : theme.strain,
                             track: theme.track, height: 8)
                        Text("\(Int((muscle.fraction * 100).rounded()))")
                            .font(.v(12)).monospacedDigit().foregroundStyle(theme.muted).frame(width: 28, alignment: .trailing)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional").font(.v(20)).foregroundStyle(theme.strain)
                VStack(alignment: .leading, spacing: 0) {
                    Text(day.training ?? "Kein Training geplant").font(.v(15))
                    Text(day.trainingDetail ?? "Ruhetag").font(.v(12, .medium)).foregroundStyle(theme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .vGlass(theme, radius: 14)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var summary: String {
        let ready = day.muscles.filter { $0.fraction >= 0.67 }.count
        return "\(ready) von \(day.muscles.count) bereit"
    }
}

/// Groß C: der Tag als Zeitleiste (Schlaf, Essen, Training, jetzt) mit den drei Werten darunter.
struct LargeFlowVariant: View {
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                VCaption(text: "Tagesfluss", theme: theme)
                Text("\(day.recoveryWord) · Bettzeit \(day.bedtimeText)").font(.v(20)).lineLimit(1).minimumScaleFactor(0.7)
            }
            timeline
            VStack(spacing: 10) {
                bar("Recovery", day.recovery, theme.recovery(day.recovery))
                bar("Schlaf", day.sleep, theme.sleep)
                bar("Strain", day.strain, theme.strain)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Image(systemName: "sparkle").font(.v(12)).foregroundStyle(theme.accent)
                Text(day.coach ?? "Noch keine Einschätzung").font(.v(13, .medium)).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var timeline: some View {
        VStack(spacing: 4) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.track).frame(height: 18)
                    ForEach(Array(day.flow.enumerated()), id: \.offset) { _, mark in
                        mark.view(width: width, theme: theme)
                    }
                    if let now = day.nowFraction {
                        Capsule().fill(theme.ink).frame(width: 3, height: 28).offset(x: width * now - 1.5)
                    }
                }
                .frame(height: 28)
            }
            .frame(height: 28)
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { hour in
                    Text(hour).font(.v(10, .medium)).foregroundStyle(theme.muted)
                    if hour != "24" { Spacer(minLength: 0) }
                }
            }
        }
    }

    private func bar(_ title: String, _ value: Int?, _ tint: Color) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.v(13, .medium)).foregroundStyle(theme.muted).frame(width: 70, alignment: .leading)
            VBar(fraction: Double(value ?? 0) / 100, tint: tint, track: theme.track, height: 8)
            Text(value.map(String.init) ?? "–").font(.v(15)).monospacedDigit().frame(width: 30, alignment: .trailing)
        }
    }
}

private extension WidgetDay.FlowMark {
    @ViewBuilder func view(width: CGFloat, theme: WidgetVariantTheme) -> some View {
        switch kind {
        case .sleep:
            Capsule().fill(theme.sleep).frame(width: max(10, width * (end - start)), height: 18).offset(x: width * start)
        case .workout:
            Capsule().fill(theme.strain).frame(width: max(10, width * (end - start)), height: 18).offset(x: width * start)
        case .meal:
            Circle().fill(theme.accent).frame(width: 10, height: 10).offset(x: width * start - 5)
        }
    }
}
