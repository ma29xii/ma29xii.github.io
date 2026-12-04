import Foundation

/// Schlafdaten sind da, der Score fehlt (er braucht Aktivität des Vortags, siehe `ScoreEngine.measuredNeedForLastNight`).
/// Dann zeigen Ring, Detail und VoiceOver die gemessene Dauer und den Grund statt „Keine Messung“.
extension DashboardDay {
    static let sleepScoreReason = "Score braucht Aktivität des Vortags"

    /// Gemessene Schlafdauer, nur wenn Schlaf da ist und der Score fehlt.
    var sleepDurationWithoutScore: TimeInterval? {
        guard sleepScore == nil, let asleep = day.sleep?.asleep, asleep.isFinite, asleep > 0 else { return nil }
        return asleep
    }

    /// Gesprochener Wert eines Rings; beim Schlaf ohne Score Dauer und Grund.
    func spokenValue(for kind: RingKind) -> String {
        if kind == .sleep, let duration = sleepDurationWithoutScore {
            return "\(Format.duration(duration)) geschlafen. \(Self.sleepScoreReason)"
        }
        return DashboardRing.spokenValue(kind: kind, value: value(for: kind))
    }
}
