import Foundation

/// Schreibweise für Sätze: RPE und RIR sind zwei Wege, dieselbe Anstrengung zu nennen.
/// Quelle: Zourdos et al. 2016, J Strength Cond Res (RIR-basierte RPE-Skala): RPE 10 = keine Wiederholung übrig.
/// Vereinfachung: RPE = 10 − RIR, bei RIR ab 4 nur „4+“ (zu ungenau zu schätzen).
enum SetNotation {
    static let explanation = "RIR heißt: Wiederholungen, die du noch geschafft hättest. RPE ist dasselbe von der anderen Seite: 10 minus RIR. "
        + "RIR 2 entspricht RPE 8. Ab 4 übrig ist die Schätzung zu unsicher und wird als „4+“ gezeigt."

    /// RPE aus RIR; `nil` ohne Angabe (RIR < 0 heißt „nicht erfasst“).
    static func rpe(rir: Int?) -> Int? {
        guard let rir, rir >= 0 else { return nil }
        return max(6, 10 - min(rir, 4))
    }

    /// „RIR 2 · RPE 8“, bei 4 oder mehr „RIR 4+ · RPE 6“.
    static func text(rir: Int?) -> String? {
        guard let rir, rir >= 0, let rpe = rpe(rir: rir) else { return nil }
        return "RIR \(rir >= 4 ? "4+" : "\(rir)") · RPE \(rpe)"
    }
}

extension LiveWorkout {
    /// Erledigten Satz wieder öffnen, um Gewicht, Wiederholungen oder Reserve zu korrigieren.
    /// Die Pause läuft weiter; der Satz wird neu ausgewählt und beim nächsten Abschluss erneut gezählt.
    func reopenSet(exercise: Int, set: Int) {
        guard exercises.indices.contains(exercise), exercises[exercise].sets.indices.contains(set),
              exercises[exercise].sets[set].done else { return }
        exercises[exercise].sets[set].done = false
        exerciseIndex = exercise
        setIndex = set
        currentRIR = exercises[exercise].sets[set].rir
        persist()
        LiveTrainingActivity.update(workout: self)
    }

    /// Drop-Satz ein- oder ausschalten (nur Arbeitssätze, nur solange offen).
    func toggleDrop(exercise: Int, set: Int) {
        guard exercises.indices.contains(exercise), exercises[exercise].sets.indices.contains(set),
              !exercises[exercise].sets[set].isWarmup, !exercises[exercise].sets[set].done else { return }
        exercises[exercise].sets[set].drop = exercises[exercise].sets[set].isDrop ? nil : true
        persist()
    }
}
