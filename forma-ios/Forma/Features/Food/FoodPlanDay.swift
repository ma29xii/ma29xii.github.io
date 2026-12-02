import Foundation

/// Lesender Blick auf den Essensplan eines Tages (für Coach, Training und Schlaf; ohne Datenbank und UI).
struct FoodPlanDaySummary: Equatable, Sendable {
    struct Meal: Equatable, Sendable {
        let meal: FoodMeal
        let names: [String]
        let kcal: Double
        let protein: Double
    }

    let day: Date
    /// Mahlzeiten in Tagesreihenfolge, nur mit offenen Plan-Einträgen.
    let meals: [Meal]
    /// `false`, wenn bei mindestens einem Eintrag Kalorien oder Eiweiß unbekannt sind (Summen dann Untergrenzen).
    let complete: Bool
    var kcal: Double { meals.reduce(0) { $0 + $1.kcal } }
    var protein: Double { meals.reduce(0) { $0 + $1.protein } }
}

enum FoodPlanDay {
    static func summary(day: Date, entries: [FoodPlanEntry], calendar: Calendar = .forma) -> FoodPlanDaySummary {
        let open = entries.filter { !$0.logged && calendar.isDate($0.day, inSameDayAs: day) }
        var complete = true
        let meals = [FoodMeal.breakfast, .lunch, .dinner, .snack].compactMap { meal -> FoodPlanDaySummary.Meal? in
            let own = open.filter { $0.meal == meal }
            guard !own.isEmpty else { return nil }
            var protein = 0.0
            for entry in own {
                if let value = entry.nutrients?.values[.protein], value.isFinite { protein += value } else { complete = false }
                if entry.kcal == nil { complete = false }
            }
            return .init(meal: meal, names: own.map(\.product.name), kcal: own.reduce(0) { $0 + ($1.kcal ?? 0) }, protein: protein)
        }
        return FoodPlanDaySummary(day: calendar.startOfDay(for: day), meals: meals, complete: complete)
    }
}
