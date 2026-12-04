import SwiftUI

/// Körper-Wetter und Energie-Kurve als Today-Kacheln im kastenlosen Look. Die Logik liegt in `Features/Neu`
/// (`BodyWeather`, `EnergyCurve`); hier nur Darstellung mit den App-Farben und -Schriften.

/// Wetter aus Recovery, Schlaf und Stress (Stress 0 bis 3 wird auf 0 bis 100 gedehnt).
enum TodayWeather {
    static func make(snapshot: DashboardDay, stress: Double?) -> BodyWeather {
        BodyWeather.make(recovery: snapshot.recovery.map(Double.init),
                         sleep: snapshot.value(for: .sleep).map(Double.init),
                         stress: stress.map { $0 / 3 * 100 })
    }
}

/// Oberste Kachel: der Tag als Wetterbericht, ein Satz.
struct BodyWeatherTile: View {
    let wetter: BodyWeather

    var body: some View {
        DashboardCard {
            HStack(spacing: Space.s4) {
                Image(systemName: wetter.symbol)
                    .font(.system(size: 36))
                    .symbolRenderingMode(.multicolor)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.s1) {
                    Label("Körper-Wetter", systemImage: "cloud.sun")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Text(wetter.titel)
                        .font(.formaDisplay)
                        .foregroundStyle(Theme.textPrimary)
                    Text(wetter.satz)
                        .font(.formaCaption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .cardPadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Körper-Wetter: \(wetter.titel). \(wetter.satz)")
        .accessibilityIdentifier("today.bodyweather")
    }
}

/// Hintergrund hinter Today: das Mesh nur als leiser Farbhauch, damit Text lesbar bleibt.
/// Läuft nur, solange Today sichtbar ist, mit 10 fps. Bei „Bewegung reduzieren“, „Transparenz reduzieren“
/// und Stromsparmodus steht er still (ein Bild, kein Zeitgeber).
struct BodyWeatherScreenBackground: View {
    let wetter: BodyWeather
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        let still = reduceMotion || reduceTransparency || lowPower || FormaApp.isUITest
        TimelineView(.animation(minimumInterval: 1.0 / 10.0, paused: still)) { context in
            MeshGradient(width: 3, height: 3,
                         points: BodyWeatherMesh.punkte(t: still ? 0 : context.date.timeIntervalSinceReferenceDate),
                         colors: wetter.farben)
        }
        .animation(.smooth(duration: 1.2), value: wetter)
        .opacity(0.26)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}

/// Energie-Kurve aus den letzten ~28 Nächten: Kurve, Jetzt-Punkt, drei Fenster. Eine Schätzung, keine Messung.
struct EnergyCurveTile: View {
    @Environment(DataHub.self) private var hub
    let sleepDebtHours: Double

    var body: some View {
        let calendar = Calendar.forma
        let nights = hub.longDays.suffix(28).compactMap { day in
            day.sleep.map { EnergySleep(start: $0.start, end: $0.end) }
        }
        if let last = nights.last {
            TimelineView(.everyMinute) { context in
                content(nights: nights, last: last, now: context.date, calendar: calendar)
            }
        }
    }

    private func content(nights: [EnergySleep], last: EnergySleep, now: Date, calendar: Calendar) -> some View {
        let wake = last.end.timeIntervalSince(calendar.startOfDay(for: last.end)) / 60
        let current = now.timeIntervalSince(calendar.startOfDay(for: now)) / 60
        let points = EnergyCurve.kurve(schlafschuldStunden: sleepDebtHours)
        let windows = EnergyCurve.fenster(aufwachenMinuten: wake, schlafschuldStunden: sleepDebtHours)
        let chrono = EnergyCurve.chronotyp(nights: nights, calendar: calendar)
        let hoursNow = (current - wake) / 60
        return DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack {
                    Label("Energie heute", systemImage: "bolt.horizontal")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: Space.s2)
                    if let chrono {
                        Text(chrono.typ.rawValue)
                            .font(.formaCaptionStrong)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                curve(points, hoursNow: hoursNow)
                    .frame(height: 110)
                    .accessibilityHidden(true)
                ForEach(windows, id: \.titel) { window in
                    HStack {
                        Text(window.titel).font(.formaBody).foregroundStyle(Theme.textPrimary)
                        Spacer(minLength: Space.s2)
                        Text("\(EnergyCurve.uhrzeit(window.von)) – \(EnergyCurve.uhrzeit(window.bis))")
                            .font(.formaCaptionStrong.monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                if let chrono, chrono.socialJetlagMinuten >= 30 {
                    Text("Social Jetlag: \(Int(chrono.socialJetlagMinuten.rounded())) Min Unterschied zwischen Wochenende und Woche.")
                        .font(.formaCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Text("Schätzung aus deinen Schlafzeiten, keine Messung.")
                    .font(.formaMicro)
                    .foregroundStyle(Theme.textTertiary)
            }
            .cardPadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Energie heute")
        .accessibilityValue(windows.map { "\($0.titel) \(EnergyCurve.uhrzeit($0.von)) bis \(EnergyCurve.uhrzeit($0.bis))" }
            .joined(separator: ", ") + ". Schätzung, keine Messung.")
        .accessibilityIdentifier("today.energycurve")
    }

    private func curve(_ points: [EnergyCurve.Punkt], hoursNow: Double) -> some View {
        Canvas { context, size in
            func point(_ p: EnergyCurve.Punkt) -> CGPoint {
                CGPoint(x: size.width * p.stunde / 16, y: size.height * (1 - 0.1 - 0.8 * p.wert))
            }
            var path = Path()
            for (index, p) in points.enumerated() {
                index == 0 ? path.move(to: point(p)) : path.addLine(to: point(p))
            }
            context.stroke(path, with: .color(Theme.accent),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            if (0...16).contains(hoursNow), let near = points.min(by: { abs($0.stunde - hoursNow) < abs($1.stunde - hoursNow) }) {
                let c = point(near)
                let dot = Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12))
                context.fill(dot, with: .color(Theme.textPrimary))
                context.stroke(dot, with: .color(Theme.accent), lineWidth: 3)
            }
        }
    }
}
