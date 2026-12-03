import Foundation

/// Doppelte Progression: schafft man in allen Arbeitssätzen das obere Ende des Wiederholungsbereichs, steigt das Gewicht.
struct ProgressionSuggestion: Equatable, Sendable {
    var weight: Double
    var reps: Int
    var increased: Bool

    static func next(lastSets: [LiftSet], repRange: ClosedRange<Int>, increment: Double = 2.5) -> ProgressionSuggestion? {
        let work = lastSets.filter { $0.reps > 0 && $0.weight.isFinite && $0.weight >= 0 }
        guard let top = work.map(\.weight).max() else { return nil }
        let atTop = work.filter { $0.weight == top }
        if atTop.allSatisfy({ $0.reps >= repRange.upperBound }) {
            return ProgressionSuggestion(weight: top + increment, reps: repRange.lowerBound, increased: true)
        }
        let worst = atTop.map(\.reps).min() ?? repRange.lowerBound
        return ProgressionSuggestion(weight: top, reps: min(repRange.upperBound, max(worst + 1, repRange.lowerBound)), increased: false)
    }
}
