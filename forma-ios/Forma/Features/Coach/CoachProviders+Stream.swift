import Foundation

/// Gestreamte Online-Antworten. Gleiche Schlüssel, Einwilligung und Gesprächsprüfung wie `reply`.
extension CoachProviders {
    /// Zeilen der Antwort (Server-Sent Events). Austauschbar für Tests.
    typealias LineTransport = @Sendable (URLRequest) -> AsyncThrowingStream<String, any Error>

    /// Textstücke der Antwort. Ohne Anthropic-Schlüssel, mit Fotos oder wenn der Strom vor dem ersten Text scheitert,
    /// antwortet der bisherige Weg (mit OpenAI-Rückfall) und die Antwort wird Wort für Wort ausgegeben.
    @MainActor
    static func replyStream(
        context: String, history: [ChatMessage], images: [Data] = [], personal: String = "",
        send: @escaping LineTransport = fetchLines
    ) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task { @MainActor in
                do {
                    let access = try outgoingAccess(withPhotos: !images.isEmpty)
                    let current = conversationID
                    guard history.last?.conversationID == current else { throw CancellationError() }
                    let eligible = history.filter { $0.conversationID == current }
                    let maySend: @Sendable () -> Bool = { conversationID == current && access.maySend() }
                    var started = false
                    if images.isEmpty, let key = access.keys.anthropic, !key.isEmpty {
                        let prompt = try makePrompt(context: context, history: eligible, images: [], personal: personal)
                        let request = try anthropicRequest(key: key, prompt: prompt, timeout: 30, stream: true)
                        do {
                            for try await line in send(request) {
                                try checkConsent(maySend)
                                switch CoachStreamDecoder.event(forLine: line) {
                                case .text(let text): started = true; continuation.yield(text)
                                case .failure: throw ReplyError.invalidResponse
                                case .done: continuation.finish(); return
                                case nil: break
                                }
                            }
                            if started { continuation.finish(); return }
                            throw ReplyError.invalidResponse
                        } catch {
                            // Nach dem ersten Text zählt der Fehler; davor übernimmt der gewohnte Weg.
                            if started || error is CancellationError { throw error }
                            try checkConsent(maySend)
                        }
                    }
                    let text = try await replyInCurrentConversation(
                        context: context, history: eligible, images: images, personal: personal,
                        anthropicKey: access.keys.anthropic, openAIKey: access.keys.openAI, maySend: maySend
                    )
                    for try await word in PacedCoachReplySource.stream(text) { continuation.yield(word) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Zeilen einer laufenden Antwort. Keine Weiterleitungen, Gesamtdauer begrenzt.
    static func fetchLines(_ request: URLRequest) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = request.timeoutInterval
                config.timeoutIntervalForResource = 120
                let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
                defer { session.invalidateAndCancel() }
                do {
                    let (bytes, response) = try await session.bytes(for: request)
                    guard let status = (response as? HTTPURLResponse)?.statusCode else { throw ReplyError.invalidResponse }
                    guard status == 200 else { throw ReplyError.httpStatus(status) }
                    for try await line in bytes.lines { continuation.yield(line) }
                    continuation.finish()
                } catch {
                    let cancelled = error is CancellationError || (error as? URLError)?.code == .cancelled
                    continuation.finish(throwing: cancelled ? CancellationError() : error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
