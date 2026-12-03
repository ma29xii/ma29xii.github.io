import Foundation

extension Int {
    /// Gerundeter Wert; bei NaN, unendlich oder zu großen Werten `fallback` statt Absturz.
    init(finite value: Double, fallback: Int = 0) {
        self = value.isFinite && abs(value) < 1e15 ? Int(value.rounded()) : fallback
    }
}
