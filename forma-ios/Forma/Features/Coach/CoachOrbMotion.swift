import Foundation

/// Die Bewegung des Orb als reine Rechnung: Tempo, Energie und Wärme je Zustand. Die Ansicht zeichnet nur.
enum CoachOrbMotion {
    /// Wie schnell die Formen driften.
    static func speed(for state: CoachCallState) -> Double {
        switch state {
        case .off: 0.5
        case .listening: 0.9
        case .thinking: 2.2
        case .speaking: 1.5
        }
    }

    /// Ziel der Ausschläge (0 ruhig, 1 voll). Zuhören folgt der Lautstärke, Sprechen pulsiert wie eine Stimme.
    /// `sinceWord`: Sekunden seit dem letzten gesprochenen Wort. Jedes Wort gibt einen Impuls, der in 0,2 s ausklingt.
    static func targetEnergy(for state: CoachCallState, level: Double, time: Double, sinceWord: Double? = nil) -> Double {
        let level = min(max(level, 0), 1)
        switch state {
        case .off: return 0.12
        case .listening: return 0.2 + 0.8 * level
        case .thinking: return 0.45
        case .speaking:
            if let sinceWord { return 0.4 + 0.4 * exp(-max(sinceWord, 0) / 0.2) }
            return 0.5 + 0.25 * sin(time * 5.3) * sin(time * 1.7 + 1)
        }
    }

    /// Nur „denkt“ färbt sich warm; alles andere bleibt im Forma-Grün.
    static func targetWarmth(for state: CoachCallState) -> Double { state == .thinking ? 1 : 0 }

    /// Weiches Nachziehen. Steigende Werte folgen schnell (Stimme setzt sofort ein), fallende langsam (klingt aus).
    static func eased(_ current: Double, toward target: Double, dt: Double) -> Double {
        let rate = target > current ? 14.0 : 5.0
        return current + (target - current) * (1 - exp(-rate * max(dt, 0)))
    }
}

/// Führt Phase, Energie und Wärme von Bild zu Bild fort, damit ein Zustandswechsel nie springt.
final class CoachOrbClock {
    struct Frame: Equatable {
        /// Fortschritt des Rings „reagiert“ von 0 bis 1; `nil`, wenn keiner läuft.
        var reaction: Double?
        var phase = 0.0
        var energy = 0.12
        var warmth = 0.0
    }

    private(set) var frame = Frame()
    private var last: Date?

    static let reactionDuration = 0.7

    /// `snap`: bei „Bewegung reduzieren“ sofort auf den Zielwert, ohne Nachziehen.
    func advance(to date: Date, state: CoachCallState, level: Double, snap: Bool,
                 lastWordAt: Date? = nil, reactedAt: Date? = nil) -> Frame {
        let dt = last.map { min(date.timeIntervalSince($0), 0.1) } ?? 0
        last = date
        let time = date.timeIntervalSinceReferenceDate
        let energy = CoachOrbMotion.targetEnergy(
            for: state, level: level, time: snap ? 0 : time, sinceWord: lastWordAt.map { date.timeIntervalSince($0) })
        let warmth = CoachOrbMotion.targetWarmth(for: state)
        if snap {
            frame = Frame(phase: 0, energy: energy, warmth: warmth)
        } else {
            frame.phase += dt * CoachOrbMotion.speed(for: state)
            frame.energy = CoachOrbMotion.eased(frame.energy, toward: energy, dt: dt)
            frame.warmth = CoachOrbMotion.eased(frame.warmth, toward: warmth, dt: dt * 0.35)
        }
        let progress = reactedAt.map { date.timeIntervalSince($0) / Self.reactionDuration }
        // Bei „Bewegung reduzieren“ läuft kein Ring.
        frame.reaction = progress.flatMap { !snap && (0..<1).contains($0) ? $0 : nil }
        return frame
    }
}
