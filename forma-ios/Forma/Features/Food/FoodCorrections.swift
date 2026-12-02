import Foundation

/// Merkt sich, wie Maxi Foto-Schätzungen korrigiert (je Lebensmittelname ein Mengenfaktor, geglättet),
/// und wendet ihn bei der nächsten Schätzung desselben Lebensmittels an. Nur lokal auf dem Gerät.
enum FoodCorrections {
    static let key = "forma.food.photoCorrections"
    static let allowed = 0.3...3.0
    /// Gewicht der neuen Korrektur gegenüber der bisherigen.
    static let weight = 0.5

    static func ratio(for name: String, defaults: UserDefaults = .standard) -> Double? {
        (defaults.dictionary(forKey: key) as? [String: Double])?[normalized(name)]
    }

    static func adjusted(_ grams: Double, name: String, defaults: UserDefaults = .standard) -> Double {
        guard let ratio = ratio(for: name, defaults: defaults), grams.isFinite else { return grams }
        return (grams * ratio).rounded()
    }

    /// Nur sichtbare Korrekturen (mehr als 5 %) werden gemerkt.
    static func remember(name: String, guessed: Double, chosen: Double, defaults: UserDefaults = .standard) {
        guard guessed.isFinite, chosen.isFinite, guessed > 0, chosen > 0, abs(chosen / guessed - 1) > 0.05 else { return }
        let new = min(allowed.upperBound, max(allowed.lowerBound, chosen / guessed))
        var all = (defaults.dictionary(forKey: key) as? [String: Double]) ?? [:]
        let id = normalized(name)
        all[id] = all[id].map { $0 * (1 - weight) + new * weight } ?? new
        defaults.set(all, forKey: key)
    }

    private static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
