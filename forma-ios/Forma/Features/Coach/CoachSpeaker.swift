import AVFoundation
import Observation

/// Liest Coach-Antworten vor (`AVSpeechSynthesizer`, deutsche Stimme).
@MainActor
@Observable
final class CoachSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false
    /// Wann das letzte Wort begann. Der Orb pulst damit, denn die Systemstimme liefert keine Pegel.
    private(set) var lastWordAt: Date?
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var completion: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Spricht den Text ohne Markdown-Zeichen. `completion` läuft nur, wenn der Text zu Ende gesprochen wurde.
    func speak(_ markdown: String, completion: (() -> Void)? = nil) {
        stop()
        let text = Self.plainText(markdown)
        guard !text.isEmpty else { completion?(); return }
        self.completion = completion
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = CoachVoice.best()
        // Etwas ruhiger und tiefer klingt erwachsener und klarer als der Standard.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.97
        utterance.pitchMultiplier = 0.94
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        completion = nil
        isSpeaking = false
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// Markdown so, wie man es sagen würde: ohne Sternchen, Rauten, Backticks und Listenpunkte; Links nur mit Text.
    nonisolated static func plainText(_ markdown: String) -> String {
        var text = markdown
        let rules: [(String, String)] = [
            (#"```[a-zA-Z]*\n?"#, ""),
            (#"\[([^\]]+)\]\([^)]*\)"#, "$1"),
            (#"(?m)^\s{0,3}#{1,6}\s+"#, ""),
            (#"(?m)^\s*(?:[-*•]|\d+\.)\s+"#, ""),
            (#"[*_`]+"#, "")
        ]
        for (pattern, template) in rules {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        Task { @MainActor in self.lastWordAt = .now }
    }

    private func finished() {
        guard isSpeaking else { return }
        isSpeaking = false
        let done = completion
        completion = nil
        done?()
    }
}
