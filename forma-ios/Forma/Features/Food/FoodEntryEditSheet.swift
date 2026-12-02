import SwiftData
import SwiftUI

/// Gespeicherten Eintrag ändern: Menge (Nährwerte rechnen mit) und Mahlzeit.
struct FoodEntryEditSheet: View {
    let entry: FoodEntry

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var amountText: String
    @State private var meal: FoodMeal
    @State private var saveError = false

    init(entry: FoodEntry) {
        self.entry = entry
        _amountText = State(initialValue: FoodText.input(entry.amount))
        _meal = State(initialValue: entry.meal)
    }

    private var amount: Double? { FoodText.decimal(amountText).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Space.s2) {
                        TextField("Menge", text: $amountText)
                            .font(.formaNumber)
                            .keyboardType(.decimalPad)
                            .accessibilityLabel("Menge")
                            .frame(minHeight: 44)
                        Text(entry.unit == "Portion" ? "Portionen" : entry.unit)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Picker("Mahlzeit", selection: $meal) {
                        ForEach(FoodMeal.allCases) { Text($0.title).tag($0) }
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text(entry.name).formaLabelStyle()
                }
                .listRowBackground(Theme.card)
            }
            .formaScreen()
            .navigationTitle("Eintrag ändern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: save).disabled(amount == nil)
                }
            }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Die Änderung konnte nicht gespeichert werden. Versuch es noch einmal.")
            }
        }
        .presentationDetents([.medium])
        .accessibilityIdentifier("food.edit")
    }

    private func save() {
        guard let amount else { return }
        do {
            try FoodEntry.saveChange(in: context) {
                entry.rescale(to: amount)
                entry.mealRaw = meal.rawValue
            }
            dismiss()
        } catch {
            saveError = true
        }
    }
}
