import AVFoundation
import Observation
import Speech

/// Spracheingabe: hört zu (`Speech`), zeigt den Text live und meldet eine Äußerung, wenn es kurz still wird.
@MainActor
@Observable
final class CoachDictation {
    enum StartError: Error { case unavailable }

    static let silenceBeforeSend: Duration = .milliseconds(800)

    private(set) var transcript = ""
    private(set) var isListening = false
    /// Lautstärke der Stimme, 0 bis 1, weich nachgezogen. Treibt den Orb.
    private(set) var level = 0.0
    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var recognition: SFSpeechRecognitionTask?
    @ObservationIgnored private var silence: Task<Void, Never>?
    @ObservationIgnored private var onUtterance: ((String) -> Void)?
    @ObservationIgnored private var tapInstalled = false
    /// Bekommt jeden Pegel. Der Anruf erkennt daran, dass jemand dazwischenredet.
    @ObservationIgnored var onLevel: ((Double) -> Void)?

    /// Mikrofon und Spracherkennung. Beides muss erlaubt sein.
    /// `nonisolated`: Der Rückruf von `requestAuthorization` kommt auf einer Hintergrund-Queue. Entstünde die Closure
    /// im MainActor, bräche Swift 6 dort mit einer Isolationsprüfung ab (der Absturz beim Tippen auf die Kugel).
    nonisolated static func requestAccess() async -> Bool {
        let speech = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Beginnt zuzuhören. `onUtterance` bekommt den Text, sobald nach Sprache 0,8 Sekunden Stille folgt.
    func start(onUtterance: @escaping (String) -> Void) throws {
        stop()
        guard let recognizer, recognizer.isAvailable else { throw StartError.unavailable }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .duckOthers])
        try session.setActive(true)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        self.request = request
        self.onUtterance = onUtterance
        transcript = ""

        guard session.isInputAvailable else { throw StartError.unavailable }
        let input = engine.inputNode
        // Echo- und Rauschunterdrückung des Systems, damit der Coach sich nicht selbst hört. Scheitert es, geht es ohne.
        try? input.setVoiceProcessingEnabled(true)
        let format = input.outputFormat(forBus: 0)
        // Ein Format ohne Abtastrate oder Kanäle lässt `installTap` mit einer Objective-C-Ausnahme abstürzen.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw StartError.unavailable }
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tap(into: request, level: { value in
            Task { @MainActor [weak self] in self?.hear(level: value) }
        }))
        tapInstalled = true
        engine.prepare()
        try engine.start()
        isListening = true

        recognition = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler { [weak self] text, failed in
            Task { @MainActor in self?.heard(text, failed: failed) }
        })
    }

    // Diese Rückrufe kommen von Audio- und Erkennungs-Threads. Sie entstehen bewusst außerhalb des MainActor,
    // sonst bricht Swift 6 beim Aufruf ab.
    private nonisolated static func tap(
        into request: SFSpeechAudioBufferRecognitionRequest, level: @escaping @Sendable (Double) -> Void
    ) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let sink = request
        return { buffer, _ in
            sink.append(buffer)
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            let count = Int(buffer.frameLength)
            var sum: Float = 0
            for index in 0..<count { sum += samples[index] * samples[index] }
            level(CoachDictation.level(fromRMS: Double((sum / Float(count)).squareRoot())))
        }
    }

    /// Von der Effektivspannung zur Anzeige: -50 dB und leiser sind 0, -10 dB und lauter sind 1.
    nonisolated static func level(fromRMS rms: Double) -> Double {
        let decibel = 20 * log10(max(rms, 1e-6))
        return min(max((decibel + 50) / 40, 0), 1)
    }

    /// Steigt sofort, fällt langsam: Die Kugel klingt nach, statt zu flackern.
    nonisolated static func smoothed(previous: Double, new: Double) -> Double { max(new, previous * 0.82) }

    private func hear(level new: Double) {
        guard isListening else { return }
        level = Self.smoothed(previous: level, new: new)
        onLevel?(level)
    }

    private nonisolated static func resultHandler(
        _ deliver: @escaping @Sendable (String?, Bool) -> Void
    ) -> (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in deliver(result?.bestTranscription.formattedString, error != nil) }
    }

    func stop() {
        silence?.cancel()
        silence = nil
        recognition?.cancel()
        recognition = nil
        request?.endAudio()
        request = nil
        onUtterance = nil
        // Auch nach einem gescheiterten `engine.start()` den Tap entfernen, sonst stürzt der nächste Start ab.
        // Ohne Tap bleibt der Eingangsknoten unberührt (er legt sich sonst vor der Audio-Session an).
        if tapInstalled {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        isListening = false
        level = 0
    }

    private func heard(_ text: String?, failed: Bool) {
        guard isListening else { return }
        if let text, !text.isEmpty {
            transcript = text
            silence?.cancel()
            silence = Task {
                try? await Task.sleep(for: Self.silenceBeforeSend)
                guard !Task.isCancelled else { return }
                commit()
            }
        } else if failed {
            stop()
        }
    }

    private func commit() {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let deliver = onUtterance
        stop()
        if !text.isEmpty { deliver?(text) }
    }
}
