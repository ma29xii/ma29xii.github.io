import SwiftUI

/// „Training erkannt?“ (G13): Vorschlag aus Puls und aktiver Energie. Erst nach „Ja“ wird etwas gespeichert.
struct AutoWorkoutCard: View {
    @Environment(DataHub.self) private var hub
    @State private var dismissedHere: Set<Date> = []

    var body: some View {
        let rest = hub.today.restingHR ?? hub.baseline(\.restingHR)?.mean
        let hidden = AutoWorkoutStore.dismissed().union(dismissedHere)
        let found = hub.isSample ? [] : AutoWorkoutDetector.detect(hours: hub.hours, restingHR: rest,
                                                                   workouts: hub.today.workouts, dismissed: hidden)
        if let candidate = found.last {
            DashboardCard {
                HStack(spacing: Space.s3) {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        Label("Training erkannt", systemImage: "figure.mixed.cardio")
                            .font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                        Text("\(candidate.suggestedName) · \(candidate.start.formatted(.dateTime.hour().minute().locale(.german)))–\(candidate.end.formatted(.dateTime.hour().minute().locale(.german)))")
                            .font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                        if let hr = candidate.averageHeartRate {
                            Text("Puls im Schnitt \(Format.number(hr)) bpm · \(Format.number(candidate.energy)) kcal aktiv")
                                .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        AutoWorkoutStore.dismiss(candidate)
                        dismissedHere.insert(candidate.start)
                    } label: {
                        Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Verwerfen")
                    .accessibilityIdentifier("today.autoworkout.dismiss")
                    Button {
                        hub.confirmAutoWorkout(candidate)
                    } label: {
                        Image(systemName: "checkmark").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityLabel("Speichern")
                    .accessibilityIdentifier("today.autoworkout.confirm")
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("today.autoworkout")
        }
    }
}
