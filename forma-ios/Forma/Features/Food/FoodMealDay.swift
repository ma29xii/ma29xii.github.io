import Foundation

/// Eine Zeile unter einer Mahlzeit: schon gegessen oder noch geplant.
struct FoodMealRow: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let kcal: Double?
    let isPlanned: Bool
    /// Dateiname des Fotos in `FoodPhotoStore`; mit Foto wird die Zeile zur Bildkarte.
    var photoFile: String? = nil
}

/// Eine Mahlzeit des Tages mit getrennten Summen für Erfasstes und Geplantes.
struct FoodMealSection: Identifiable, Equatable, Sendable {
    let meal: FoodMeal
    let title: String
    let rows: [FoodMealRow]

    var id: FoodMeal { meal }
    var logged: FoodSum { FoodSum(rows.filter { !$0.isPlanned }.map(\.kcal)) }
    var planned: FoodSum { FoodSum(rows.filter(\.isPlanned).map(\.kcal)) }
}

enum FoodMealDay {
    /// Mahlzeiten in Tagesreihenfolge. Es erscheinen die Mahlzeiten des gewählten Rhythmus
    /// und jede andere, sobald dort etwas steht – so geht nie ein Eintrag verloren.
    static func sections(rows: [(meal: FoodMeal, row: FoodMealRow)], mealsPerDay: Int) -> [FoodMealSection] {
        let order: [FoodMeal] = [.breakfast, .lunch, .dinner, .snack]
        let rhythm = Set(MealPlanLogic.slots(mealsPerDay).map(\.meal))
        return order.compactMap { meal in
            let own = rows.filter { $0.meal == meal }.map { $0.row }
            guard rhythm.contains(meal) || !own.isEmpty else { return nil }
            // Gegessenes zuerst, dann Geplantes – innerhalb davon in der Reihenfolge der Eingabe.
            // Bei einer Mahlzeit am Tag heißt sie „Hauptmahlzeit“.
            let title = MealPlanSettings.clamp(mealsPerDay) == 1 && meal == .dinner ? "Hauptmahlzeit" : meal.title
            return FoodMealSection(meal: meal, title: title, rows: own.filter { !$0.isPlanned } + own.filter(\.isPlanned))
        }
    }

    /// Anteil (0 bis 1) von `value` an `goal`; ohne gültiges Ziel 0.
    static func fraction(_ value: Double, of goal: Double) -> Double {
        guard value.isFinite, goal.isFinite, goal > 0 else { return 0 }
        return min(1, max(0, value / goal))
    }
}
