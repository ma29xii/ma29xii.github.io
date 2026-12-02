import AVFoundation
import Foundation
import Observation
import UIKit

/// Anruf-Modus mit Speech und AVSpeechSynthesizer: hört zu, wartet auf die Antwort, spricht sie und hört wieder zu.
/// Die Entscheidungen trifft `CoachCallMachine`; diese Klasse führt ihre Aufträge mit Mikrofon und Stimme aus.
/// Ein Realtime-Dienst kann `CoachCallEngine` später anstelle dieser Klasse erfüllen.
@MainActor
@Observable
final class CoachVoiceSession: CoachCallEngine {
    private var machine = CoachCallMachine()
    private(set) var startedAt: Date?
    private(set) var deniedAccess = false
    private(set) var unavailable = false
    @ObservationIgnored private var isStarting = false
    /// Warum der Anruf von selbst endete (Unterbrechung, Hintergrund); die Ansicht zeigt es einmal.
    var endNotice: String?
    private(set) var reactedAt: Date?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var pendingReply = ""
    let dictation = CoachDictation()
    let speaker = CoachSpeaker()
    /// Wird mit der erkannten Äußerung aufgerufen; der Aufrufer schickt sie an den Coach.
    @ObservationIgnored var onUtterance: (String) -> Void = { _ in }

    init() {
        // Der Pegel treibt beim Sprechen das Dazwischenreden (Barge-in).
        dictation.onLevel = { [weak self] level in self?.apply(.level(level)) }
    }

    var state: CoachCallState { machine.state }
    var isMuted: Bool { machine.isMuted }
    var isActive: Bool { machine.state != .off }
    var level: Double { machine.state == .listening && !machine.isMuted ? dictation.level : 0 }
    var transcript: String { dictation.transcript }
    var lastWordAt: Date? { speaker.lastWordAt }

    func start() async {
        // Doppeltipp: Während die Erlaubnis erfragt wird, ist der Anruf noch nicht aktiv. Ohne diese Sperre starten zwei Anrufe.
        guard !isActive, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        deniedAccess = false
        unavailable = false
        let allowed = await CoachDictation.requestAccess()
        // Die Ansicht kann während der Abfrage geschlossen worden sein (`end()` setzt `isStarting` zurück).
        guard isStarting else { return }
        guard allowed else { deniedAccess = true; return }
        startedAt = .now
        endNotice = nil
        watchForInterruptions()
        apply(.start)
    }

    func end() { end(notice: nil) }

    /// Auflegen. Mit `notice` sagt die Ansicht danach, warum der Anruf endete.
    func end(notice: String?) {
        isStarting = false
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers = []
        if let notice { endNotice = notice }
        startedAt = nil
        apply(.end)
    }

    /// Stumm: Der Coach hört nicht mit, antwortet aber weiter, was schon gefragt ist.
    func toggleMute() { apply(.toggleMute) }

    /// Antippen: Sprechen unterbrechen und selbst weiterreden.
    func interrupt() { apply(.interrupt) }

    /// Antwort ist da: vorlesen, danach wieder zuhören.
    func speak(_ reply: String) {
        pendingReply = reply
        apply(.replyReady)
    }

    /// Antwort kam nicht (Fehler oder Abbruch): weiter zuhören statt hängen zu bleiben.
    func replyEnded() { apply(.replyFailed) }

    private func apply(_ event: CoachCallMachine.Event) {
        for effect in machine.handle(event) {
            switch effect {
            case .listen: listen()
            case .stopListening: dictation.stop()
            case .speak:
                reactedAt = .now
                speaker.speak(pendingReply) { [weak self] in self?.apply(.speechFinished) }
            case .stopSpeaking: speaker.stop()
            case .send(let text):
                reactedAt = .now
                onUtterance(text)
            }
        }
    }

    private func listen() {
        do {
            try dictation.start { [weak self] text in self?.apply(.heard(text)) }
        } catch {
            unavailable = true
            end()
        }
    }

    /// Ein Anruf oder Siri nimmt das Mikrofon, oder die App geht in den Hintergrund: Der Anruf endet mit Hinweis.
    /// Es gibt bewusst kein Hintergrund-Audio (schont Akku und Datenschutz).
    private func watchForInterruptions() {
        let center = NotificationCenter.default
        for observer in observers { center.removeObserver(observer) }
        observers = []
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            Task { @MainActor in
                if began { self?.end(notice: "Der Anruf wurde unterbrochen.") }
            }
        })
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.end(notice: "Der Anruf endet, wenn Health im Hintergrund ist.") }
        })
    }
}
