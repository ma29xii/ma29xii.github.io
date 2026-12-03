import SwiftUI

/// Erholungszeit als Zeile unter „Bereit für“: beide Kacheln sagten dasselbe, Today zeigt sie als eine.
struct RecoveryTimeLine: View {
    @Environment(DataHub.self) private var hub
    @AppStorage(DayModeStore.key) private var storedMode = ""
    /// Auf Detailseiten als eigene Karte; die Karte entsteht nur, wenn es eine Schätzung gibt.
    var asCard = false

    static func estimate(hub: DataHub, storedMode: String) -> RecoveryTimeEstimate? {
        guard !hub.isSample else { return nil }
        return RecoveryTimeEstimate.make(
            days: hub.longDays,
            recovery: hub.availability.recovery ? hub.scores.recovery : nil,
            illness: IllnessAssessment.current(day: hub.today, history: hub.history)?.level,
            sickMode: DayModeLog(encoded: storedMode).mode(on: .now) == .sick)
    }

    static func readyText(_ estimate: RecoveryTimeEstimate) -> String {
        "Ab " + estimate.readyAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    var body: some View {
        if let estimate = Self.estimate(hub: hub, storedMode: storedMode) {
            if asCard { DashboardCard { row(estimate).cardPadding() } } else { row(estimate) }
        }
    }

    private func row(_ estimate: RecoveryTimeEstimate) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Label("Erholungszeit", systemImage: "hourglass")
                .font(.formaCaptionStrong)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Space.s2)
            Text(estimate.isReady ? estimate.title : Self.readyText(estimate))
                .font(.formaCaptionStrong.monospacedDigit())
                .foregroundStyle(estimate.isReady ? Theme.textPrimary : Theme.older)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today.recoverytime")
    }
}
