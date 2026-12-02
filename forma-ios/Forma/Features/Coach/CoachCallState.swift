import Foundation

/// Was der Coach im Gespräch gerade tut. Orb und Anruf-Ansicht kennen nur diesen Zustand, nicht die Technik dahinter.
enum CoachCallState: Equatable, Sendable {
    case off
    case listening
    case thinking
    case speaking
}

/// Alles, was die Anruf-Ansicht von einer Sprachverbindung braucht. Heute spricht `CoachVoiceSession` (Speech und
/// AVSpeechSynthesizer) dieses Protokoll; ein Realtime-Dienst kann es später genauso erfüllen, ohne die Ansicht zu ändern.
@MainActor
protocol CoachCallEngine: AnyObject {
    var state: CoachCallState { get }
    /// Lautstärke der eigenen Stimme, 0 bis 1.
    var level: Double { get }
    /// Was gerade erkannt wurde.
    var transcript: String { get }
    var isMuted: Bool { get }
    var startedAt: Date? { get }
    /// Letztes gesprochenes Wort des Coach (Impuls für den Orb) und letzte Reaktion (Ring).
    var lastWordAt: Date? { get }
    var reactedAt: Date? { get }
    func toggleMute()
    /// Sprechen des Coach unterbrechen und selbst reden.
    func interrupt()
    /// Auflegen.
    func end()
}

extension CoachCallState {
    /// Für den Rundgang: `-orbState listening` zeigt den Orb fest in diesem Zustand.
    static func preview(arguments: [String] = ProcessInfo.processInfo.arguments) -> CoachCallState? {
        guard let index = arguments.firstIndex(of: "-orbState"), arguments.indices.contains(index + 1) else { return nil }
        switch arguments[index + 1] {
        case "idle": return .off
        case "listening": return .listening
        case "thinking": return .thinking
        case "speaking": return .speaking
        default: return nil
        }
    }
}
