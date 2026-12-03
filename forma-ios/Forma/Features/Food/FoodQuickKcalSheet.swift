import SwiftData
import SwiftUI

/// Schnell-Kalorien: nur eine Zahl (und ein Name) eintragen, wenn es kein Produkt gibt.
struct FoodQuickKcalSheet: View {
    let meal: FoodMeal?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.foodLogDay) private var logDay
    @State private var name = ""
    @State private var kcalText = ""
    @State private var selectedMeal: FoodMeal
    @State private var saveError = false

    init(meal: FoodMeal?) {
        self.meal = meal
        _selectedMeal = State(initialValue: meal ?? .current())
    }

    private var kcal: Double? { FoodText.decimal(kcalText).flatMap { $0 > 0 && $0 <= 10_000 ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Kalorien", text: $kcalText)
                        .font(.formaNumber)
                        .keyboardType(.decimalPad)
                        .frame(minHeight: 44)
                    TextField("Name (optional)", text: $name)
                        .frame(minHeight: 44)
                    Picker("Mahlzeit", selection: $selectedMeal) {
                        ForEach(FoodMeal.allCases) { Text($0.title).tag($0) }
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("kcal eintragen").formaLabelStyle()
                }
                .listRowBackground(Theme.card)
            }
            .formaScreen()
            .navigationTitle("Schnell-Kalorien")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Eintragen", action: save).disabled(kcal == nil)
                }
            }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Der Eintrag konnte nicht gespeichert werden. Versuch es noch einmal.")
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard let kcal, let entry = Self.entry(kcal: kcal, name: name, meal: selectedMeal,
                                               date: FoodLogDate.timestamp(day: logDay)) else { return }
        do {
            try FoodEntry.saveChange(in: context) { context.insert(entry) }
            dismiss()
        } catch {
            saveError = true
        }
    }

    /// Eine „Portion“ mit nur Energie; alle anderen Nährwerte bleiben unbekannt (Summen zeigen dann „≥“).
    nonisolated static func entry(kcal: Double, name: String, meal: FoodMeal, date: Date) -> FoodEntry? {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let product = FoodProduct(code: "quick-" + UUID().uuidString, name: title.isEmpty ? "Schnell-Kalorien" : title,
                                  brand: nil, base: .grams, servingSize: nil, per100: FoodNutrients(),
                                  perServing: FoodNutrients(values: [.energy: kcal]))
        guard let nutrients = product.nutrients(for: 1, in: .servings) else { return nil }
        return FoodEntry(date: date, meal: meal, product: product, amount: 1, in: .servings, nutrients: nutrients)
    }
}
