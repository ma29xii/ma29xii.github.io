import SwiftUI

/// Ruhetag oder aktive Erholung vorschlagen (F15). Erscheint nur, wenn mehrere Werte dafür sprechen.
struct RestDayCard: View {
    @Environment(DataHub.self) private var hub
    @AppStorage(DayModeStore.key) private var storedMode = ""
    @State private var showsExplanation = false

    private var advice: RestDayAdvice? {
        guard !hub.isSample else { return nil }
        let now = Date.now
        let days = hub.longDays
        return RestDayAdvice.make(
            recovery: hub.availability.recovery ? hub.scores.recovery : nil,
            load: LoadTrend.evaluate(days: days, endingAt: now),
            illness: IllnessAssessment.current(day: hub.today, history: hub.history)?.level,
            sickMode: DayModeLog(encoded: storedMode).mode(on: now) == .sick,
            trainingStreak: RestDayAdvice.trainingStreak(days: days, endingAt: now))
    }

    var body: some View {
        if let advice {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s2) {
                    Label(advice.kind.title, systemImage: advice.kind.systemImage)
                        .font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                    Text(advice.kind.detail).font(.formaBody).foregroundStyle(Theme.textSecondary)
                    ForEach(advice.reasons, id: \.self) { reason in
                        Text("· " + reason).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(RestDayAdvice.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            .padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("training.restday")
        }
    }
}
