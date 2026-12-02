import SwiftUI

/// Bettzeit als Komfortfenster (±15 min), Schlafbedarf als Bereich und Zyklus-Zeiten als Hilfe. Alles Richtwerte.
struct SleepComfortSection: View {
    let window: SleepPlanner.Window?
    let need: SleepPlanner.Need
    let age: Double?
    @State private var showsExplanation = false

    private func clock(_ date: Date) -> String { date.formatted(.dateTime.hour().minute().locale(.german)) }

    var body: some View {
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                DashboardHeading(title: "Bettzeit-Fenster")
                if let window {
                    let comfort = SleepRequirement.comfortWindow(bed: window.bed)
                    HStack {
                        Text("Ins Bett").font(.formaBody)
                        Spacer(minLength: Space.s2)
                        Text("\(clock(comfort.lowerBound))–\(clock(comfort.upperBound))").font(.formaValue.monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                    ForEach(SleepRequirement.cycleBedtimes(wake: window.wake), id: \.cycles) { entry in
                        HStack {
                            Text("\(entry.cycles) Zyklen").font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            Spacer(minLength: Space.s2)
                            Text("\(clock(entry.window.lowerBound))–\(clock(entry.window.upperBound))")
                                .font(.formaCaption.monospacedDigit()).foregroundStyle(Theme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Text("Dein Bedarf: \(Format.duration(need.duration)) · Richtwert für dein Alter \(SleepRequirement.rangeText(age: age))")
                    .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                    VStack(alignment: .leading, spacing: Space.s2) {
                        Text(SleepRequirement.explanation)
                        Text(SleepRequirement.comfortExplanation)
                    }
                    .font(.formaCaption).foregroundStyle(Theme.textSecondary).padding(.top, Space.s1)
                }
                .font(.formaCaptionStrong)
                .frame(minHeight: 44)
            }
            .padding(Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("sleepplan.comfort")
    }
}
