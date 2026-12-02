import Foundation

/// Speisekarten-Modus: Gerichte vom Foto einer Karte nach dem Rest-Budget ordnen.
enum FoodMenu {
    /// Was zum Rest passt, steht oben (das nächste unter dem Rest zuerst), danach das Größere.
    /// Ohne bekannten Rest bleibt die Reihenfolge der Karte.
    static func ranked(_ portions: [FoodPhotoPortion], remainingKcal: Double?) -> [FoodPhotoPortion] {
        guard let remaining = remainingKcal, remaining.isFinite, remaining > 0 else { return portions }
        func kcal(_ portion: FoodPhotoPortion) -> Double { portion.nutrients?.values[.energy] ?? .infinity }
        let fits = portions.filter { kcal($0) <= remaining }.sorted { kcal($0) > kcal($1) }
        let over = portions.filter { kcal($0) > remaining }.sorted { kcal($0) < kcal($1) }
        return fits + over
    }

    static func fits(_ portion: FoodPhotoPortion, remainingKcal: Double?) -> Bool {
        guard let remainingKcal, let kcal = portion.nutrients?.values[.energy] else { return false }
        return kcal <= remainingKcal
    }
}
