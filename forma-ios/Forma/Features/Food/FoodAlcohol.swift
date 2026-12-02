import SwiftData
import SwiftUI

/// Alkohol-Tracking: ein Getränk eintragen, die reinen Alkohol-Gramm merkt sich der Eintrag.
/// Die Auswertung gegen Schlaf und HRV am Folgetag liest später `FoodAlcohol.grams(of:)` je Tag.
enum FoodAlcohol {
    struct Drink: Identifiable, Equatable, Sendable {
        let name: String
        let milliliters: Double
        /// Alkoholgehalt in Volumenprozent.
        let abv: Double
        let kcal: Double
        var id: String { name }
        var grams: Double { FoodAlcohol.grams(milliliters: milliliters, abv: abv) }
    }

    /// Dichte von Ethanol: 0,789 g/ml.
    static func grams(milliliters: Double, abv: Double) -> Double {
        guard milliliters.isFinite, abv.isFinite, milliliters > 0, abv > 0 else { return 0 }
        return milliliters * abv / 100 * 0.789
    }

    static let presets = [
        Drink(name: "Bier", milliliters: 330, abv: 5, kcal: 140),
        Drink(name: "Wein", milliliters: 150, abv: 12, kcal: 125),
        Drink(name: "Sekt", milliliters: 100, abv: 11, kcal: 80),
        Drink(name: "Spirituose", milliliters: 40, abv: 40, kcal: 95),
        Drink(name: "Cocktail", milliliters: 200, abv: 12, kcal: 220)
    ]

    /// Alkohol des Tages in Gramm.
    static func grams(of entries: [FoodEntry]) -> Double {
        entries.compactMap(\.alcoholGrams).filter(\.isFinite).reduce(0, +)
    }

    static func entry(_ drink: Drink, meal: FoodMeal, date: Date) -> FoodEntry? {
        let product = FoodProduct(code: "alcohol-" + drink.name.lowercased(), name: drink.name, brand: nil,
                                  base: .milliliters, servingSize: nil, per100: FoodNutrients(),
                                  perServing: FoodNutrients(values: [.energy: drink.kcal]))
        guard let nutrients = product.nutrients(for: 1, in: .servings) else { return nil }
        let entry = FoodEntry(date: date, meal: meal, product: product, amount: 1, in: .servings, nutrients: nutrients)
        entry.alcoholGrams = drink.grams
        return entry
    }
}

/// Getränk antippen = eingetragen, ohne Urteil.
struct FoodAlcoholSheet: View {
    let meal: FoodMeal?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.foodLogDay) private var logDay
    @State private var saveError = false

    var body: some View {
        NavigationStack {
            List(FoodAlcohol.presets) { drink in
                Button { log(drink) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: Space.s1) {
                            Text(drink.name).font(.formaRowTitle)
                            Text("\(FoodText.number(drink.milliliters)) ml · \(FoodText.number(drink.abv, digits: 1)) % · \(FoodText.number(drink.grams)) g Alkohol")
                                .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Text("\(FoodText.number(drink.kcal)) kcal").font(.formaValue)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("food.drink." + drink.id)
            }
            .formaScreen()
            .navigationTitle("Getränk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Der Eintrag konnte nicht gespeichert werden. Versuch es noch einmal.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func log(_ drink: FoodAlcohol.Drink) {
        guard let entry = FoodAlcohol.entry(drink, meal: meal ?? .current(), date: FoodLogDate.timestamp(day: logDay)) else { return }
        do {
            try FoodEntry.saveChange(in: context) { context.insert(entry) }
            dismiss()
        } catch {
            saveError = true
        }
    }
}
