import Foundation

extension Progression {
    /// Doppelte Progression (Wiederholungsbereich `Ziel…Ziel+2`) als Ergänzung zur Reserve-Regel in `plan`.
    /// Nur wenn die Reserve-Regel keine Steigerung vorschlägt und das Gewicht vom letzten Mal gehalten wird:
    /// - noch nicht am oberen Ende: Wiederholungsziel +1 (höchstens das obere Ende),
    /// - alle Sätze am oberen Ende: Gewicht als Vorschlag (+2,5 kg), Wiederholungen bleiben beim Ziel.
    struct DoubleStep: Equatable {
        var reps: Int
        var suggestedWeight: Double?
        var note: String?
    }

    static func doubleStep(plan: Plan, targetReps: Int, lastWork: [(weight: Double, reps: Int)]) -> DoubleStep {
        let keep = DoubleStep(reps: targetReps, suggestedWeight: nil, note: nil)
        guard !plan.increased, targetReps > 0, (lastWork.map(\.weight).max() ?? 0) > 0,
              let suggestion = ProgressionSuggestion.next(lastSets: lastWork, repRange: targetReps...(targetReps + 2)),
              suggestion.weight == plan.weight || suggestion.increased else { return keep }
        if suggestion.increased {
            return DoubleStep(reps: targetReps, suggestedWeight: suggestion.weight,
                              note: "Letztes Mal überall \(targetReps + 2) Wdh. geschafft")
        }
        return DoubleStep(reps: suggestion.reps, suggestedWeight: nil, note: nil)
    }
}

extension WeightUnit {
    /// Anzahl der Anzeigeeinheiten je Kilogramm (Gewichte werden intern immer in kg gespeichert).
    var perKg: Double { self == .kg ? 1 : 2.20462 }
}

extension LiveWorkout {
    /// Gewicht (kg) und Wiederholungen des aktuellen Satzes setzen, z. B. aus der Tastatureingabe. Ungültiges wird ignoriert.
    func setCurrent(weight: Double? = nil, reps: Int? = nil) {
        guard exercises.indices.contains(exerciseIndex), exercises[exerciseIndex].sets.indices.contains(setIndex),
              !exercises[exerciseIndex].sets[setIndex].done else { return }
        if let weight, weight.isFinite, weight >= 0 {
            exercises[exerciseIndex].sets[setIndex].weight = min(1000, (weight * 4).rounded() / 4)
        }
        if let reps { exercises[exerciseIndex].sets[setIndex].reps = min(100, max(1, reps)) }
        persist()
    }

    /// Satz entfernen (langes Drücken). Die Auswahl folgt der Satz-ID: Bleibt der gewählte Satz, bleibt die Auswahl;
    /// sonst springt sie auf den nächsten offenen Satz und die Reserve wird zurückgesetzt.
    func removeSet(exercise: Int, set: Int) {
        guard exercises.indices.contains(exercise), exercises[exercise].sets.indices.contains(set) else { return }
        let selectedID = currentSet?.id
        let selectedExercise = exerciseIndex
        exercises[exercise].sets.remove(at: set)
        if let selectedID, exercises.indices.contains(selectedExercise),
           let s = exercises[selectedExercise].sets.firstIndex(where: { $0.id == selectedID && !$0.done }) {
            setIndex = s
        } else if let e = exercises.indices.first(where: { i in exercises[i].sets.contains { !$0.done } }),
                  let s = exercises[e].sets.firstIndex(where: { !$0.done }) {
            exerciseIndex = e
            setIndex = s
            currentRIR = nil   // die Reserve gehörte zum gelöschten Satz
        }
        // Kein offener Satz mehr: Pause und Mitteilung enden wie beim Abschluss des letzten Satzes.
        if !exercises.contains(where: { ex in ex.sets.contains { !$0.done } }) {
            currentRIR = nil
            skipRest()
            return
        }
        persist()
        LiveTrainingActivity.update(workout: self)
    }
}
