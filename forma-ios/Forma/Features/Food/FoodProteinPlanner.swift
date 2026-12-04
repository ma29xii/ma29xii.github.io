import Foundation

/// Lokale Plan-Erzeugung nach Eiweiß-Ziel und Mahlzeitenzahl statt nach Kalorien: Jede Mahlzeit bekommt ihren Anteil
/// am Eiweiß-Tagesziel, das Rezept mit dem passendsten Eiweißgehalt und eine Portionsgröße, die dieses Ziel trifft.
/// Kalorien ergeben sich nebenbei und steuern nichts. Ohne gültiges Eiweißziel gilt der alte kcal-Rückfall.
enum FoodProteinPlanner {
    /// Portionen in Viertelschritten, damit die Mengen alltagstauglich bleiben.
    static let portionStep = 0.25
    /// Weder Mini-Portionen noch Riesenteller: Was darüber oder darunter läge, wählt lieber ein anderes Rezept.
    static let portionRange = 0.5...2.0

    nonisolated static func portions(for dish: MealPlanDish, proteinTarget: Double) -> Double {
        guard dish.protein > 0, proteinTarget.isFinite, proteinTarget > 0 else { return 1 }
        let stepped = (proteinTarget / dish.protein / portionStep).rounded() * portionStep
        return min(portionRange.upperBound, max(portionRange.lowerBound, stepped))
    }

    /// Das Rezept, dessen Eiweißgehalt dem Ziel am nächsten liegt. Bereits Genutztes (`avoid`) kommt zuletzt,
    /// ebenso Rezepte, die nur mit einer Portion außerhalb von `portionRange` passen.
    nonisolated static func dish(proteinTarget: Double, avoid: Set<String> = [],
                                 recipes: [MealPlanDish] = MealPlanLogic.recipes) -> MealPlanDish {
        guard proteinTarget.isFinite, proteinTarget > 0, !recipes.isEmpty else {
            return MealPlanLogic.fallbackDish(targetKcal: 0, avoid: avoid)
        }
        let avoided = Set(avoid.map { $0.lowercased() })
        let ranked = recipes.filter { $0.protein > 0 }.map { recipe -> (dish: MealPlanDish, key: [Double]) in
            let factor = proteinTarget / recipe.protein
            let inRange = portionRange.contains(factor)
            return (recipe, [avoided.contains(recipe.name.lowercased()) ? 1 : 0, inRange ? 0 : 1, abs(log(factor))])
        }
        guard let best = ranked.min(by: { $0.key.lexicographicallyPrecedes($1.key) }) else {
            return MealPlanLogic.fallbackDish(targetKcal: 0, avoid: avoid)
        }
        var dish = best.dish
        dish.portions = portions(for: dish, proteinTarget: proteinTarget)
        return dish
    }

    /// Ein Gericht je Mahlzeit und Tag. Gerichte wiederholen sich erst, wenn alle dran waren.
    nonisolated static func plan(_ request: MealPlanRequest) -> [[MealPlanDish]] {
        guard request.protein.isFinite, request.protein > 0 else { return MealPlanLogic.fallbackPlan(request) }
        let slots = MealPlanLogic.slots(request.meals)
        var picked = Set<String>()
        return (0..<max(0, request.days)).map { dayIndex in
            let dayProtein = request.proteinByDay.indices.contains(dayIndex) && request.proteinByDay[dayIndex] > 0
                ? request.proteinByDay[dayIndex] : request.protein
            return slots.map { slot in
                if picked.count >= MealPlanLogic.recipes.count { picked = [] }
                let chosen = dish(proteinTarget: dayProtein * slot.share, avoid: picked.union(request.avoid))
                picked.insert(chosen.name)
                return chosen
            }
        }
    }
}
