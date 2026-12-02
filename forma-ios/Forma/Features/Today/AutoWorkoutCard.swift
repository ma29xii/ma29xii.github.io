import SwiftUI

/// „Training erkannt?“ (G13): Vorschlag aus Puls und aktiver Energie. Erst nach „Ja“ wird etwas gespeichert.
struct AutoWorkoutCard: View {
    @Environment(DataHub.self) private var hub
    @State private var dismissedHere: Set<Date> = []
    @State private var showsExplanation = false

    var body: some View {
        let rest = hub.today.restingHR ?? hub.baseline(\.restingHR)?.mean
        let hidden = AutoWorkoutStore.dismissed().union(dismissedHere)
        let found = hub.isSample ? [] : AutoWorkoutDetector.detect(hours: hub.hours, restingHR: rest,
                                                                   workouts: hub.today.workouts, dismissed: hidden)
        if let candidate = found.last {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Label("Training erkannt?", systemImage: "figure.mixed.cardio")
                        .font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    Text("\(candidate.start.formatted(.dateTime.hour().minute().locale(.german)))–\(candidate.end.formatted(.dateTime.hour().minute().locale(.german))) · \(candidate.suggestedName)")
                        .font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                    if let hr = candidate.averageHeartRate {
                        Text("Puls im Schnitt \(Format.number(hr)) bpm · \(Format.number(candidate.energy)) kcal aktiv")
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    HStack(spacing: Space.s2) {
                        Button {
                            hub.confirmAutoWorkout(candidate)
                        } label: { Text("Ja, speichern").frame(maxWidth: .infinity, minHeight: 44) }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("today.autoworkout.confirm")
                        Button {
                            AutoWorkoutStore.dismiss(candidate)
                            dismissedHere.insert(candidate.start)
                        } label: { Text("Nein").frame(maxWidth: .infinity, minHeight: 44) }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("today.autoworkout.dismiss")
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(AutoWorkoutDetector.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            .padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("today.autoworkout")
        }
    }
}
