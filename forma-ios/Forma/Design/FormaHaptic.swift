import SwiftUI

/// Eine Tabelle für alle Haptik, damit Ton und Gefühl überall gleich sind.
/// Haptik und Bild feuern im selben Zustandswechsel. Keine Haptik beim Scrollen oder bei Datenaktualisierungen.
enum FormaHaptic: CaseIterable, Sendable {
    /// Auswahl wechseln (Dock, Design, Zeitraum).
    case selection
    /// Hauptaktion antippen (Senden, Start).
    case action
    /// Erfolg (Mahlzeit gespeichert, Satz fertig, Rekord).
    case success
    /// Zähler hoch (Wasser, Portion).
    case increase
    /// Zähler runter.
    case decrease
    /// Raster einrasten (Portion, Rest-Timer).
    case alignment
    /// Warnung (Kalorien über Ziel, Gewicht unplausibel).
    case warning
    /// Coach-Antwort fertig, einmal, nicht pro Wort.
    case coachDone

    var feedback: SensoryFeedback {
        switch self {
        case .selection: .selection
        case .action: .impact(weight: .medium)
        case .success: .success
        case .increase: .increase
        case .decrease: .decrease
        case .alignment: .alignment
        case .warning: .warning
        case .coachDone: .impact(weight: .light)
        }
    }
}

extension View {
    /// Spielt die Haptik, wenn sich `trigger` ändert.
    func formaHaptic<T: Equatable>(_ haptic: FormaHaptic, trigger: T) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger)
    }
}
