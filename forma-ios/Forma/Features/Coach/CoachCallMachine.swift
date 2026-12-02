import Foundation

/// Der Zustandsautomat des Anrufs als reine Rechnung: Ereignis rein, Zustand und Aufträge raus.
/// `CoachVoiceSession` führt die Aufträge mit Mikrofon und Stimme aus; Tests füttern ihn mit simulierten Pegeln.
struct CoachCallMachine: Equatable {
    enum Event: Equatable {
        case start
        /// Eine erkannte Äußerung (nach Stille).
        case heard(String)
        /// Die Antwort ist da und wird gesprochen.
        case replyReady
        /// Die Antwort kam nicht (Fehler, Abbruch).
        case replyFailed
        case speechFinished
        /// Pegel des Mikrofons, 0 bis 1, während der Coach spricht.
        case level(Double)
        case toggleMute
        /// Tippen auf die Kugel.
        case interrupt
        case end
    }

    enum Effect: Equatable {
        case listen
        case stopListening
        case speak
        case stopSpeaking
        case send(String)
    }

    /// So laut und so lange muss man in die Stimme des Coach hineinreden, damit sie schweigt (Barge-in).
    static let bargeInLevel = 0.5
    static let bargeInFrames = 8

    private(set) var state: CoachCallState = .off
    private(set) var isMuted = false
    private var loudFrames = 0

    mutating func handle(_ event: Event) -> [Effect] {
        switch event {
        case .start:
            guard state == .off else { return [] }
            state = .listening
            isMuted = false
            return [.listen]

        case .heard(let text):
            switch state {
            case .listening where !isMuted:
                state = .thinking
                return [.send(text)]
            case .speaking:
                // Das war das Echo der eigenen Stimme: verwerfen und weiter zuhören.
                return isMuted ? [] : [.listen]
            default:
                return []
            }

        case .replyReady:
            guard state == .thinking else { return [] }
            state = .speaking
            loudFrames = 0
            // Das Mikrofon bleibt an, damit man dazwischenreden kann.
            return isMuted ? [.speak] : [.speak, .listen]

        case .replyFailed:
            guard state == .thinking else { return [] }
            state = .listening
            return isMuted ? [] : [.listen]

        case .speechFinished:
            guard state == .speaking else { return [] }
            state = .listening
            return isMuted ? [] : [.listen]

        case .level(let level):
            guard state == .speaking, !isMuted else { return [] }
            loudFrames = level >= Self.bargeInLevel ? loudFrames + 1 : 0
            guard loudFrames >= Self.bargeInFrames else { return [] }
            loudFrames = 0
            state = .listening
            return [.stopSpeaking, .listen]

        case .toggleMute:
            guard state != .off else { return [] }
            isMuted.toggle()
            if isMuted { return [.stopListening] }
            return state == .listening || state == .speaking ? [.listen] : []

        case .interrupt:
            guard state == .speaking else { return [] }
            state = .listening
            return isMuted ? [.stopSpeaking] : [.stopSpeaking, .listen]

        case .end:
            state = .off
            isMuted = false
            loudFrames = 0
            return [.stopListening, .stopSpeaking]
        }
    }
}
