import SwiftData
import SwiftUI

/// Abschnitt in „Ziele“: realer Energiebedarf aus Gewichtstrend und Aufnahme, Zielanpassung höchstens wöchentlich.
struct FoodAdaptiveSection: View {
    @Environment(DataHub.self) private var hub
    @Query private var entries: [FoodEntry]
    @Query private var weights: [FoodWeightEntry]
    @AppStorage(FoodSettings.adaptiveTargetKey) private var adaptiveTarget = 0.0
    @AppStorage(FoodSettings.adaptiveAppliedKey) private var appliedAt = 0.0
    @AppStorage(FoodSettings.weeklyGoalKey) private var weeklyGoal = 0.0

    init() {
        let start = Calendar.forma.date(byAdding: .day, value: -FoodAdaptive.windowDays, to: Date.now.startOfDay) ?? .distantPast
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= start })
        // Die Rechnung schaut nur in dasselbe Fenster zurück.
        _weights = Query(filter: #Predicate<FoodWeightEntry> { $0.date >= start }, sort: \FoodWeightEntry.date)
    }

    private struct Goal: Identifiable {
        let kg: Double
        let title: String
        var id: Double { kg }
    }

    private static let goals = [Goal(kg: 0, title: "Halten"), Goal(kg: -0.25, title: "−0,25 kg pro Woche"),
                                Goal(kg: -0.5, title: "−0,5 kg pro Woche"), Goal(kg: 0.25, title: "+0,25 kg pro Woche")]

    var body: some View {
        let weightList = FoodAdaptive.merged(manual: weights.map { (date: $0.date, kg: $0.kilograms) },
                                             healthKit: hub.healthKitWeights.map { (date: $0.date, kg: $0.kg) })
        let intake = entries.compactMap { entry in entry.energy.map { (day: entry.date, kcal: $0) } }
        let estimate = FoodAdaptive.estimate(weights: weightList, intake: intake)
        Section {
            if let estimate {
                LabeledContent("Dein Bedarf", value: "ca. \(FoodText.number((estimate.tdee / 10).rounded() * 10)) kcal")
                LabeledContent("Gewichtstrend", value: trendText(estimate.weeklyChangeKg))
                Picker("Ziel", selection: $weeklyGoal) {
                    ForEach(Self.goals) { Text($0.title).tag($0.kg) }
                }
                .frame(minHeight: 44)
                let suggested = FoodAdaptive.target(tdee: estimate.tdee, weeklyGoalKg: weeklyGoal)
                LabeledContent("Vorschlag", value: "\(FoodText.number(suggested)) kcal")
                    .font(.formaRowTitle)
                applyButtons(suggested: suggested)
            } else {
                let progress = FoodAdaptive.progress(weights: weightList, intake: intake)
                Text("Noch zu wenig Daten: \(progress.loggedDays) von \(FoodAdaptive.minimumLoggedDays) Tagen erfasst, \(progress.weighIns) von \(FoodAdaptive.minimumWeighIns) Wiegungen.")
                    .font(.formaBody)
                    .foregroundStyle(Theme.textSecondary)
            }
            DisclosureGroup("Wie wird das berechnet?") {
                Text("Forma vergleicht, was du in den letzten drei Wochen gegessen hast, mit der Veränderung deines Gewichts. Das Gewicht wird geglättet, damit Wasser und Tagesschwankungen nicht zählen. Ein Kilo Körpergewicht entspricht etwa 7.700 kcal. Bedarf = durchschnittliche Aufnahme − Gewichtstrend × 7.700 kcal. Nur Tage mit mindestens 800 erfassten kcal zählen. Das Ziel ändert sich höchstens einmal pro Woche und nur, wenn du es übernimmst. Prinzip der Energiebilanz: Hall et al., The Lancet 2011.")
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(minHeight: 44)
        } header: {
            Text("Angepasstes Ziel").formaLabelStyle()
        }
        .listRowBackground(Theme.card)
    }

    @ViewBuilder private func applyButtons(suggested: Double) -> some View {
        let last = appliedAt > 0 ? Date(timeIntervalSince1970: appliedAt) : nil
        Button(adaptiveTarget > 0 ? "Neu übernehmen" : "Übernehmen") {
            adaptiveTarget = suggested
            appliedAt = Date.now.timeIntervalSince1970
        }
        .disabled(!FoodAdaptive.canApply(lastApplied: last))
        .frame(minHeight: 44)
        if adaptiveTarget > 0 {
            Button("Zurück zur Berechnung", role: .destructive) { adaptiveTarget = 0 }
                .frame(minHeight: 44)
        }
    }

    private func trendText(_ kgPerWeek: Double) -> String {
        let sign = kgPerWeek > 0 ? "+" : kgPerWeek < 0 ? "−" : ""
        return "\(sign)\(FoodText.number(abs(kgPerWeek), digits: 2)) kg pro Woche"
    }
}
