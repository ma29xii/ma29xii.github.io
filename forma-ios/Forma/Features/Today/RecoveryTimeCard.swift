import SwiftUI

/// Erholungszeit-Schätzung: wann du wieder hart trainieren kannst. Blendet sich ohne Training der letzten 28 Tage und im Beispielmodus aus.
struct RecoveryTimeCard: View {
    @Environment(DataHub.self) private var hub
    @AppStorage(DayModeStore.key) private var storedMode = ""
    @State private var showsExplanation = false

    private var estimate: RecoveryTimeEstimate? {
        guard !hub.isSample else { return nil }
        return RecoveryTimeEstimate.make(
            days: hub.longDays,
            recovery: hub.availability.recovery ? hub.scores.recovery : nil,
            illness: IllnessAssessment.current(day: hub.today, history: hub.history)?.level,
            sickMode: DayModeLog(encoded: storedMode).mode(on: .now) == .sick)
    }

    var body: some View {
        if let estimate {
            DashboardCard {
                // Wie „Bereit für“ (A): Kopfzeile, große Aussage, eine Zeile Zeit, Gründe klein.
                VStack(alignment: .leading, spacing: Space.s3) {
                    Label("Erholungszeit", systemImage: "hourglass")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Text(estimate.title)
                        .font(.formaDisplay)
                        .foregroundStyle(estimate.isReady ? Theme.textPrimary : Theme.older)
                        .minimumScaleFactor(0.7)
                    if !estimate.isReady {
                        Text("Ab " + estimate.readyAt.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                            .font(.formaCaptionStrong.monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(estimate.reasons, id: \.self) { reason in
                        Text("· " + reason).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(RecoveryTimeEstimate.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            .padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("today.recoverytime")
        }
    }
}
