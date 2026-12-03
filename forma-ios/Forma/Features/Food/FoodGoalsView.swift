import SwiftData
import SwiftUI
import UIKit

/// Kalorien- und Makro-Ziele, Körpergröße.
struct FoodGoalsView: View {
    let target: Double
    /// Berechnete Tagesziele (Gewicht, Kalorienziel); ohne Angabe gilt die einfache Aufteilung.
    var proteinAuto: Double?
    var carbsAuto: Double?

    init(target: Double, proteinAuto: Double? = nil, carbsAuto: Double? = nil) {
        self.target = target
        self.proteinAuto = proteinAuto
        self.carbsAuto = carbsAuto
    }
    @AppStorage(FoodSettings.proteinGoalKey) private var protein = 0.0
    @AppStorage(FoodSettings.carbsGoalKey) private var carbs = 0.0
    @AppStorage(FoodSettings.fatGoalKey) private var fat = 0.0
    @AppStorage(FoodMealReminder.enabledKey) private var mealReminders = false
    @Environment(AppState.self) private var app

    var body: some View {
        let split = FoodMacroGoals.automatic(kcal: target)
        let auto = FoodMacroGoals(protein: proteinAuto ?? split.protein, carbs: carbsAuto ?? split.carbs, fat: split.fat)
        Form {
            FoodAdaptiveSection()

            Section {
                LabeledContent("Kalorien", value: "\(FoodText.number(target)) kcal")
                NavigationLink("Körpergröße") { FoodHeightView() }
                    .frame(minHeight: 44)
            } header: {
                Text("Energie").formaLabelStyle()
            }
            .listRowBackground(Theme.card)

            Section {
                goalRow("Eiweiß", value: $protein, automatic: auto.protein)
                goalRow("Kohlenhydrate", value: $carbs, automatic: auto.carbs)
                goalRow("Fett", value: $fat, automatic: auto.fat)
                if protein > 0 || carbs > 0 || fat > 0 {
                    Button("Automatisch berechnen") {
                        protein = 0
                        carbs = 0
                        fat = 0
                    }
                    .frame(minHeight: 44)
                }
            } header: {
                Text("Makros pro Tag").formaLabelStyle()
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Ans Eintragen erinnern", isOn: $mealReminders)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("food.reminders")
            } header: {
                Text("Erinnerung").formaLabelStyle()
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle("Ziele")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: mealReminders) { _, enabled in
            guard !app.isDemo, !FormaApp.isUITest else { return }
            Task { @MainActor in
                if enabled { _ = await CoachNotifier.requestPermission() }
                // Heutige Einträge kennt erst das Tagebuch; es plant beim Zurückkehren neu.
                await FoodMealReminderCenter.refresh(enabled: mealReminders, logged: [])
            }
        }
    }

    private func goalRow(_ title: String, value: Binding<Double>, automatic: Double) -> some View {
        let shown = value.wrappedValue > 0 ? value.wrappedValue : automatic.rounded()
        return Stepper(value: Binding(get: { shown }, set: { value.wrappedValue = min(1_000, max(5, $0)) }),
                       in: 5...1_000, step: 5) {
            HStack {
                Text(title)
                Spacer()
                Text("\(FoodText.number(shown)) g").font(.formaValue).monospacedDigit()
                if value.wrappedValue <= 0 {
                    Text("auto").font(.formaMicro).foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .frame(minHeight: 44)
    }
}

private struct FoodHeightView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FoodGoal.heightKey) private var height = 0.0
    @State private var input = ""
    @State private var invalidHeight = false

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Nicht angegeben", text: $input)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel("Körpergröße")
                    Text("cm").foregroundStyle(Theme.textSecondary)
                }
                .frame(minHeight: 44)
                Button("Speichern", action: save).frame(minHeight: 44)
            } header: {
                Text("Körpergröße").formaLabelStyle()
            } footer: {
                Text(invalidHeight
                     ? "Gib 80 bis 250 cm ein oder lass das Feld leer."
                     : "Gewicht, Geburtsjahr und Geschlecht findest du unter Profil → Body.")
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle("Kalorienziel")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { input = FoodGoal.heightRange.contains(height) ? FoodText.input(height) : "" }
        .onChange(of: input) { _, _ in invalidHeight = false }
    }

    private func save() {
        if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            height = 0
        } else if let number = FoodText.decimal(input), FoodGoal.heightRange.contains(number) {
            height = number
        } else {
            invalidHeight = true
            return
        }
        dismiss()
    }
}
