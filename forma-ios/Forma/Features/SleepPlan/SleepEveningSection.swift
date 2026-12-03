import SwiftUI

/// Nickerchen, Koffein und Alkohol von heute im Schlafplan. Blendet sich ohne Inhalt aus.
struct SleepEveningSection: View {
    let need: SleepPlanner.Need
    let evening: SleepEvening?
    @State private var showsExplanation = false

    private func clock(_ date: Date) -> String { date.formatted(.dateTime.hour().minute().locale(.german)) }

    var body: some View {
        if need.napCredit > 0 || evening != nil {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    DashboardHeading(title: "Heute berücksichtigt")
                    if need.napCredit > 0 {
                        row("Nickerchen", "−\(Format.duration(need.napCredit)) Bedarf")
                    }
                    if let caffeine = evening?.caffeine {
                        row("Koffein", caffeine.isOverLimit
                            ? "\(Format.number(caffeine.atBedtime)) mg zur Bettzeit"
                            : (caffeine.latestCup.map { "Letzte Tasse bis \(clock($0))" } ?? "Kaum Rest zur Bettzeit"))
                    }
                    if let alcohol = evening?.alcohol {
                        row("Alkohol", alcohol.isTooClose
                            ? "Letztes Getränk \(clock(alcohol.lastDrink)), nur \(Format.number(max(0, alcohol.hoursBeforeBed), decimals: 1)) h vor der Bettzeit"
                            : "Letztes Getränk \(clock(alcohol.lastDrink))")
                    }
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        VStack(alignment: .leading, spacing: Space.s2) {
                            if need.napCredit > 0 {
                                Text("Nickerchen ab 10 Minuten zählen zur Hälfte, höchstens 45 Minuten. Sie verkürzen die Bettzeit für heute Nacht, ersetzen aber keine Nacht und ändern deinen Grundbedarf nicht.")
                            }
                            if evening != nil { Text(SleepEvening.explanation) }
                        }
                        .font(.formaCaption).foregroundStyle(Theme.textSecondary).padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("sleepplan.evening")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.formaBody)
            Spacer(minLength: Space.s2)
            Text(value).font(.formaCaption).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
