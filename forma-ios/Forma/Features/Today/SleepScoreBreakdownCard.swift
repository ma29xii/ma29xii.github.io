import SwiftUI

/// Beiträge zum Schlafwert (Dauer, Effizienz, Tief und REM) mit „Wie wird das berechnet?“.
/// Rechnet mit demselben Bedarf wie `ScoreEngine.scores`, die Summe der Teile ist also der angezeigte Wert.
struct SleepScoreBreakdownCard: View {
    let night: SleepNight
    let need: TimeInterval
    var napCredit: TimeInterval = 0
    @State private var showsExplanation = false

    var body: some View {
        if let breakdown = SleepScoreBreakdown.make(night, need: need, napCredit: napCredit) {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    DashboardHeading(title: "So entsteht dein Schlafwert")
                    ForEach(breakdown.parts) { part in
                        VStack(alignment: .leading, spacing: Space.s1) {
                            HStack {
                                Text(part.title).font(.formaCaptionStrong)
                                Spacer(minLength: Space.s2)
                                Text("\(Format.number(part.points)) von \(Format.number(part.maximum))")
                                    .font(.formaValue.monospacedDigit())
                            }
                            MetricScale(value: part.fraction * 100, tint: Theme.sleep)
                                .frame(height: Space.s3)
                                .accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(part.title)
                        .accessibilityValue("\(Format.number(part.points)) von \(Format.number(part.maximum)) Punkten")
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(SleepScoreBreakdown.explanation)
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary).padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("sleep.breakdown")
        }
    }
}
