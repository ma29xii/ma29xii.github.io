import SwiftData
import SwiftUI

/// Alkohol-Effekt am Folgetag (eigener Vergleich). Erscheint nur, wenn genug Alkohol- und Vergleichsnächte vorliegen.
struct AlcoholEffectCard: View {
    @Environment(DataHub.self) private var hub
    @Query private var entries: [FoodEntry]
    @State private var showsExplanation = false

    /// Nur Einträge der letzten 180 Tage mit Alkohol; der Vergleich braucht nicht mehr.
    init(now: Date = .now) {
        let start = Calendar.forma.date(byAdding: .day, value: -180, to: now) ?? now
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= start && ($0.alcoholGrams ?? 0) > 0 },
                         sort: \FoodEntry.date)
    }

    var body: some View {
        let calendar = Calendar.forma
        let byDay = Dictionary(grouping: entries.filter { ($0.alcoholGrams ?? 0) > 0 }) { calendar.startOfDay(for: $0.date) }
            .mapValues { FoodAlcohol.grams(of: $0) }
        if let result = AlcoholEffect.evaluate(days: hub.longDays, alcoholByDay: byDay) {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s2) {
                    DashboardHeading(title: "Nach Alkohol")
                    if let hr = result.restingHRDelta {
                        row("Ruhepuls", (hr >= 0 ? "+" : "") + Format.number(hr, decimals: 1) + " bpm")
                    }
                    if let hrv = result.hrvChange {
                        row("HRV", (hrv >= 0 ? "+" : "") + Format.number(hrv * 100) + " %")
                    }
                    Text("\(result.alcoholNights) Nächte nach Alkohol gegen \(result.otherNights) andere. Das ist eine Beobachtung, kein Beweis.")
                        .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                        Text(AlcoholEffect.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            .padding(.top, Space.s1)
                    }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("today.alcohol.effect")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.formaBody)
            Spacer(minLength: Space.s2)
            Text(value).font(.formaValue.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}
