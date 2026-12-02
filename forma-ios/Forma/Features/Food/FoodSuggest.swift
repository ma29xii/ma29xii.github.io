import Foundation

extension FoodTracking {
    /// Stammessen zur Tageszeit: zuerst, was bisher zu dieser Mahlzeit gegessen wurde, danach der Rest nach Häufigkeit.
    static func frequent(_ entries: [FoodEntry], for meal: FoodMeal, limit: Int) -> [FoodEntry] {
        let own = frequent(entries.filter { $0.meal == meal }, limit: limit, minimumCount: 1)
        let ownKeys = Set(own.map(\.productKey))
        let rest = frequent(entries, limit: limit * 2, minimumCount: 1).filter { !ownKeys.contains($0.productKey) }
        return Array((own + rest).prefix(limit))
    }
}
