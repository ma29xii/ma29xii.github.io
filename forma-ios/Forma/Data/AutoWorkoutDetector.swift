import Foundation

/// Auto-Workout-Erkennung (G13): schlägt ein Training vor, wenn Puls und aktive Energie einer Stunde zusammen deutlich über Ruhe liegen,
/// auch ohne viele Schritte (Yoga, Pilates, Kraft). Der Vorschlag wird nie ungefragt gespeichert.
/// HEURISTIK, nicht an Daten geprüft: Stundenwerte sind grob, kurze Einheiten unter einer Stunde fallen leicht durch.
/// Anlehnung: Pulsanstieg ab etwa 25 bpm über Ruhe entspricht grob dem Beginn moderater Intensität (ACSM, Garber et al. 2011,
/// Med Sci Sports Exerc 43:1334–1359, PMID 21694556); Yoga/Pilates liegen bei etwa 2,5 bis 3 MET (Compendium of Physical Activities,
/// Ainsworth et al. 2011, Med Sci Sports Exerc 43:1575–1581, PMID 21681120).
enum AutoWorkoutDetector {
    struct Candidate: Equatable, Identifiable, Sendable {
        let start: Date
        let end: Date
        let averageHeartRate: Double?
        let energy: Double
        let steps: Double
        var id: Date { start }
        var duration: TimeInterval { end.timeIntervalSince(start) }
        /// Wenig Schritte bei erhöhter Last: eher Yoga, Pilates oder Kraft als Laufen.
        var isQuiet: Bool { steps < AutoWorkoutDetector.quietSteps }
        var suggestedName: String { isQuiet ? "Yoga, Pilates oder Kraft" : "Training" }
    }

    static let pulseRise = 25.0
    static let minimumEnergy = 100.0
    static let strongEnergy = 250.0
    static let quietSteps = 800.0

    static func qualifies(_ hour: HourlyMetrics, restingHR: Double?) -> Bool {
        let energy = hour.activeEnergy.flatMap { $0.isFinite ? $0 : nil } ?? 0
        if energy >= strongEnergy { return true }
        guard let hr = hour.heartRate, hr.isFinite, let rest = restingHR, rest.isFinite, rest > 30 else { return false }
        return hr >= rest + pulseRise && energy >= minimumEnergy
    }

    /// Vorschläge für abgeschlossene Stunden, die nicht schon ein bekanntes Training oder abgelehnt sind.
    static func detect(hours: [HourlyMetrics], restingHR: Double?, workouts: [WorkoutSummary],
                       dismissed: Set<Date> = [], now: Date = .now) -> [Candidate] {
        let ready = hours.filter { $0.end <= now && qualifies($0, restingHR: restingHR) }.sorted { $0.start < $1.start }
        var groups: [[HourlyMetrics]] = []
        for hour in ready {
            if let last = groups.last?.last, hour.start <= last.end { groups[groups.count - 1].append(hour) } else { groups.append([hour]) }
        }
        return groups.compactMap { group in
            guard let first = group.first, let last = group.last, !dismissed.contains(first.start) else { return nil }
            let known = workouts.contains { $0.start < last.end && $0.end > first.start }
            guard !known else { return nil }
            let rates = group.compactMap(\.heartRate).filter(\.isFinite)
            return Candidate(start: first.start, end: last.end,
                             averageHeartRate: rates.isEmpty ? nil : rates.reduce(0, +) / Double(rates.count),
                             energy: group.compactMap(\.activeEnergy).filter(\.isFinite).reduce(0, +),
                             steps: group.compactMap(\.steps).filter(\.isFinite).reduce(0, +))
        }
    }

    static let explanation = """
    Health schlägt ein Training vor, wenn in einer Stunde dein Puls mindestens etwa 25 Schläge über deinem Ruhepuls liegt und du dabei \
    deutlich Energie verbraucht hast. So fallen auch ruhige Einheiten wie Yoga oder Pilates auf. Das ist eine Schätzung aus Stundenwerten, \
    keine Messung, und nicht an Daten geprüft. Es wird nichts gespeichert, bevor du bestätigst.
    """
}

/// Bestätigte und abgelehnte Vorschläge (nur auf dem Gerät).
enum AutoWorkoutStore {
    static let confirmedKey = "forma.autoworkout.confirmed"
    static let dismissedKey = "forma.autoworkout.dismissed"
    private static let keepDays = 60

    static func confirmed(in defaults: UserDefaults = .standard) -> [WorkoutSummary] {
        defaults.data(forKey: confirmedKey).flatMap { try? JSONDecoder().decode([WorkoutSummary].self, from: $0) } ?? []
    }

    static func dismissed(in defaults: UserDefaults = .standard) -> Set<Date> {
        Set((defaults.array(forKey: dismissedKey) as? [Double] ?? []).map { Date(timeIntervalSince1970: $0) })
    }

    static func confirm(_ candidate: AutoWorkoutDetector.Candidate, name: String? = nil, in defaults: UserDefaults = .standard,
                        now: Date = .now) {
        let cutoff = now.addingTimeInterval(-Double(keepDays) * 86_400)
        var list = confirmed(in: defaults).filter { $0.start >= cutoff && $0.start != candidate.start }
        list.append(WorkoutSummary(name: name ?? candidate.suggestedName, start: candidate.start, duration: candidate.duration,
                                   energy: candidate.energy > 0 ? candidate.energy : nil))
        if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: confirmedKey) }
    }

    static func dismiss(_ candidate: AutoWorkoutDetector.Candidate, in defaults: UserDefaults = .standard, now: Date = .now) {
        let cutoff = now.addingTimeInterval(-Double(keepDays) * 86_400)
        var list = dismissed(in: defaults).filter { $0 >= cutoff }
        list.insert(candidate.start)
        defaults.set(list.map(\.timeIntervalSince1970), forKey: dismissedKey)
    }
}
