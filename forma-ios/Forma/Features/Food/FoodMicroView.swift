import SwiftUI

/// Zeile unter den Tageswerten: öffnet die Vitamine und Mineralstoffe des Tages, sobald ein Eintrag Angaben hat.
struct FoodMicroLink: View {
    let entries: [FoodEntry]
    @State private var open = false

    var body: some View {
        let totals = FoodMicro.total(of: entries)
        if !totals.isEmpty {
            Button { open = true } label: {
                HStack {
                    Text("Vitamine & Mineralstoffe")
                        .font(.formaBody)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Space.s2)
                    Text("\(totals.count) von \(FoodMicro.allCases.count) bekannt")
                        .font(.formaCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(FormaPressStyle(scale: 0.98))
            .accessibilityIdentifier("food.micros")
            .sheet(isPresented: $open) { FoodMicroSheet(totals: totals) }
        }
    }
}

/// Detailansicht: Tagessumme je Nährstoff gegen den Richtwert. Die Werte sind Schätzwerte aus Produktdaten.
struct FoodMicroSheet: View {
    let totals: [FoodMicro: Double]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(FoodMicro.allCases) { micro in row(micro) }
                } footer: {
                    Text("Schätzung: Summe aus Produktdaten, die Angaben enthalten. Fehlt ein Wert, zählt das Essen dort nicht mit. Richtwerte für Erwachsene nach DGE/EFSA, kein persönlicher Bedarf.")
                }
            }
            .navigationTitle("Vitamine & Mineralstoffe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder private func row(_ micro: FoodMicro) -> some View {
        let value = totals[micro]
        let fraction = value.map { min($0 / micro.dailyTarget, 1) } ?? 0
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(micro.title).font(.formaRowTitle)
                Spacer(minLength: Space.s2)
                Text(value.map { "\(FoodText.number($0, digits: $0 < 10 ? 1 : 0)) \(micro.unit)" } ?? "keine Angabe")
                    .font(.formaValue.monospacedDigit())
                    .foregroundStyle(value == nil ? Theme.textTertiary : Theme.textPrimary)
            }
            ProgressView(value: fraction)
                .tint(Theme.accent)
                .accessibilityHidden(true)
            Text("Richtwert \(FoodText.number(micro.dailyTarget, digits: micro.dailyTarget < 10 ? 1 : 0)) \(micro.unit)")
                .font(.formaCaption)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, Space.s1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(micro.title)
        .accessibilityValue(value.map {
            "\(FoodText.number($0, digits: 1)) \(micro.unit) von \(FoodText.number(micro.dailyTarget, digits: 1)) \(micro.unit), Schätzung"
        } ?? "keine Angabe")
    }
}
