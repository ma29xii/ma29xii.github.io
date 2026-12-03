import SwiftUI

/// Nickerchen (F02): aus Daten oder von Hand eingetragen, mit Gutschrift in der Schlafschuld und Erklärung.
/// Der Schlafbedarf sinkt dadurch nicht (07-studien.md, K).
struct SleepNapCard: View {
    @Environment(DataHub.self) private var hub
    @State private var showsExplanation = false
    let day: Date

    var body: some View {
        if !hub.isSample {
            let nap = hub.days.first { $0.date == day }?.napSeconds
            let credit = nap.map(ScoreEngine.napCredit) ?? 0
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    DashboardHeading(title: "Nickerchen")
                    if let nap, nap > 0 {
                        Text(Format.duration(nap)).font(.formaBigNumber)
                        Text(credit > 0 ? "Zählt \(Format.duration(credit)) in deiner Schlafschuld"
                                        : "Unter 10 Minuten, zählt nicht")
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    } else {
                        Text("Keins eingetragen").font(.formaBody).foregroundStyle(Theme.textSecondary)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Space.s2) {
                            ForEach(NapStore.choices, id: \.self) { minutes in
                                Button("\(minutes) Min") { hub.setNap(Double(minutes) * 60, on: day) }
                                    .buttonStyle(.glass)
                                    .frame(minHeight: 44)
                                    .accessibilityLabel("Nickerchen \(minutes) Minuten eintragen")
                            }
                            if nap != nil, hub.manualNaps[NapStore.stamp(day)] != nil {
                                Button("Entfernen") { hub.setNap(nil, on: day) }
                                    .buttonStyle(.glass)
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(NapStore.explanation)
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary).padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("sleep.nap")
        }
    }
}
