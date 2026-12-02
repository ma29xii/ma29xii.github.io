import Foundation

/// Portionsregler: von einer halben bis zu zwei Portionen in Vierteln.
enum FoodPortion {
    static let range = 0.5...2.0
    static let step = 0.25

    /// Auf das nächste Viertel gerastet und in den Reglerbereich geholt; ungültige Werte werden zu einer Portion.
    static func snapped(_ value: Double) -> Double {
        guard value.isFinite else { return 1 }
        let clamped = min(range.upperBound, max(range.lowerBound, value))
        return (clamped / step).rounded() * step
    }
}
