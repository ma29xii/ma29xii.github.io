import SwiftUI

// Belastungstrend (F17) als Karte unter Training. Nur Trend, keine Verletzungsprognose.

extension LoadTrend.Zone {
    var tint: Color {
        switch self {
        case .low: Theme.textSecondary
        case .inRange: Theme.younger
        case .raised: Theme.warning
        case .high: Theme.older
        }
    }
}

/// Karte „Belastungstrend“: Verhältnis der letzten 7 Tage zu 4 Wochen und die letzten 7 Tageslasten als Balken.
struct LoadTrendCard: View {
    let days: [DayMetrics]

    var body: some View {
        let now = Date.now
        let result = LoadTrend.evaluate(days: days, endingAt: now)
        let last7 = (-6...0).map { offset -> Double? in
            let day = Calendar.forma.startOfDay(for: now).adding(days: offset)
            return days.first { Calendar.forma.isDate($0.date, inSameDayAs: day) }.map(LoadTrend.dailyLoad)
        }
        NavigationLink {
            InsightPage(title: "Belastungstrend") {
                DashboardCard {
                    VStack(alignment: .leading, spacing: Space.s2) {
                        if let result {
                            Text("\(result.zone.title) · \(Format.number(result.ratio, decimals: 2))")
                                .font(.formaHeadline).foregroundStyle(result.zone.tint)
                        } else {
                            Text("Noch zu wenig Verlauf (4 Wochen nötig)").font(.formaBody).foregroundStyle(Theme.textSecondary)
                        }
                        DashboardHeading(title: "Wie wird das berechnet?")
                        Text(LoadTrend.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    .padding(Space.card)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } label: {
            FitnessMetricCard(title: "Belastungstrend", value: result.map { $0.zone.title } ?? "–",
                              tint: result?.zone.tint ?? Theme.track, bars: last7)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Belastungstrend")
        .accessibilityValue(result.map { "\($0.zone.title), Verhältnis \(Format.number($0.ratio, decimals: 2))" } ?? "Zu wenig Verlauf")
        .accessibilityIdentifier("fitness.loadtrend")
    }
}
