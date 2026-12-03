import Foundation

/// Aufschlüsselung des Schlafwerts in seine Teile (wie die „Beiträge“ bei Oura und der Schlafwert der Apple Watch).
/// `ScoreEngine.sleepScore` rechnet über diese Struktur, die Summe der Teile ist also immer der angezeigte Wert.
struct SleepScoreBreakdown: Equatable, Sendable {
    struct Part: Equatable, Sendable, Identifiable {
        let title: String
        /// Erreichte Punkte und mögliche Punkte (Summe aller möglichen Punkte: 100).
        let points: Double
        let maximum: Double
        var id: String { title }
        var fraction: Double { maximum > 0 ? min(1, max(0, points / maximum)) : 0 }
    }

    let duration: Part
    let efficiency: Part
    /// `nil`, wenn die Nacht keine vollständigen Schlafphasen hat; dann gehen Dauer und Effizienz auf 100 hoch.
    let restorative: Part?

    var parts: [Part] { [duration, efficiency] + (restorative.map { [$0] } ?? []) }

    var total: Int {
        let raw = restorative == nil ? (duration.points + efficiency.points) / 0.8 : duration.points + efficiency.points + (restorative?.points ?? 0)
        return Int(finite: raw).clamped(1, 100)
    }

    /// `napCredit`: Gutschrift aus Nickerchen des Tages (`ScoreEngine.napCredit`), zählt nur im Dauer-Anteil.
    static func make(_ night: SleepNight, need: TimeInterval, napCredit: TimeInterval = 0) -> SleepScoreBreakdown? {
        guard night.asleep > 0 else { return nil }
        func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
        let durationFraction = min(1, (night.asleep + max(0, napCredit)) / max(need, 1))
        let duration = Part(title: "Dauer", points: durationFraction * 60, maximum: 60)
        let efficiency = Part(title: "Effizienz", points: clamp((night.efficiency - 0.75) / 0.2) * 20, maximum: 20)
        let phased = night.resolvingStages()
        guard phased.hasCompleteStages else {
            return SleepScoreBreakdown(duration: duration, efficiency: efficiency, restorative: nil)
        }
        let share = min(1, (phased.total(.deep) + phased.total(.rem)) / night.asleep)
        let restorative = Part(title: "Tief und REM", points: clamp((share - 0.25) / 0.2) * 20, maximum: 20)
        return SleepScoreBreakdown(duration: duration, efficiency: efficiency, restorative: restorative)
    }

    /// Text für „Wie wird das berechnet?“.
    static let explanation = """
    Dauer: geschlafene Zeit gegen deinen Schlafbedarf (60 Punkte). Nickerchen des Tages ab 10 Minuten zählen zur Hälfte dazu (höchstens 45 Minuten). \
    Effizienz: Anteil der Zeit im Bett, in der du schläfst; ab 75 % gibt es Punkte, ab 95 % alle 20. \
    Tief und REM: Anteil dieser Phasen am Schlaf; ab 25 % gibt es Punkte, ab 45 % alle 20. \
    Fehlen die Schlafphasen, zählen Dauer und Effizienz allein. \
    Richtwerte aus der Schlafforschung: Erwachsene brauchen meist 7 bis 9 Stunden (Hirshkowitz et al. 2015, Sleep Health 1:40–43), \
    gesunde Schlafeffizienz liegt über 85 % (Ohayon et al. 2017, Sleep Health 3:6–19). Wellness-Wert, keine Diagnose.
    """
}
