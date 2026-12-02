import Foundation

/// Rechenkern des Helden „Nächstes Training“: geschätzte Dauer und Erholungshinweis. Ohne Oberfläche, damit testbar.
enum TrainingHero {
    /// Sekunden pro Arbeitssatz (Ausführung), dazu kommt die Pause.
    static let secondsPerSet = 45

    /// Dauer in Minuten, auf 5 gerundet (mindestens 5). Nach dem letzten Satz einer Übung gibt es keine Pause.
    static func estimatedMinutes(_ items: [(sets: Int, restSeconds: Int)]) -> Int {
        let seconds = items.reduce(0) { total, item in
            guard item.sets > 0 else { return total }
            return total + item.sets * secondsPerSet + (item.sets - 1) * max(0, item.restSeconds)
        }
        guard seconds > 0 else { return 0 }
        return max(5, Int((Double(seconds) / 300).rounded()) * 5)
    }

    /// Ein Satz für den Helden aus den Hauptmuskeln der Routine, z. B. „Brust noch belastet“. `nil` ohne Muskeln.
    static func recoveryHint(_ muscles: [(name: String, state: RecoveryState)]) -> String? {
        guard !muscles.isEmpty else { return nil }
        if let loaded = muscles.first(where: { $0.state == .loaded }) { return "\(loaded.name) noch belastet" }
        if let recovering = muscles.first(where: { $0.state == .recovering }) { return "\(recovering.name) erholt sich noch" }
        return "Alle Muskeln erholt"
    }
}
