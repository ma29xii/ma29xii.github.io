import Foundation
import Observation

/// Zustand des laufenden Gesprächs: Nachrichten und die gerade streamende Antwort.
@MainActor
@Observable
final class CoachChatModel {
    enum Phase: Equatable {
        case idle
        /// Frage ist raus, noch kein Text da.
        case thinking
        /// Die Antwort wächst.
        case streaming
    }

    static let cancelledNote = "Abgebrochen. Nichts weiter wurde gesendet."

    var messages: [ChatMessage] = []
    private(set) var phase: Phase = .idle
    /// Die Antwort, die gerade wächst (für Cursor und Vorlesen nach dem Ende).
    private(set) var streamingID: ChatMessage.ID?
    private var task: Task<Void, Never>?
    private var generation = 0

    var isBusy: Bool { phase != .idle }

    /// Text der zuletzt fertigen Coach-Antwort, wenn gerade nichts streamt.
    var lastReply: ChatMessage? { isBusy ? nil : messages.last(where: { $0.role == .coach }) }

    /// Lässt die Antwort zur Frage `questionID` einlaufen. Nur ein Strom gleichzeitig.
    /// - Parameters:
    ///   - localOnly: Die Antwort bleibt auf dem iPhone und geht nie in eine spätere Anfrage.
    ///   - fallback: Text, wenn der Strom scheitert, bevor etwas ankam.
    ///   - onFinish: Läuft, wenn die Antwort vollständig ist (nicht bei Abbruch oder Fehler).
    func respond(
        to questionID: ChatMessage.ID, from stream: AsyncThrowingStream<String, any Error>, localOnly: Bool,
        fallback: @escaping () -> String, onFinish: @escaping (ChatMessage) -> Void = { _ in }
    ) {
        cancelSilently()
        generation += 1
        let mine = generation
        phase = .thinking
        task = Task {
            var replyID: ChatMessage.ID?
            do {
                for try await chunk in stream {
                    guard mine == generation else { return }
                    if let id = replyID, let index = messages.firstIndex(where: { $0.id == id }) {
                        messages[index].text += chunk
                    } else {
                        let reply = ChatMessage(role: .coach, text: chunk, localOnly: localOnly)
                        replyID = reply.id
                        streamingID = reply.id
                        messages.append(reply)
                        phase = .streaming
                    }
                }
                guard mine == generation else { return }
                finish()
                if let id = replyID, let reply = messages.first(where: { $0.id == id }) { onFinish(reply) }
            } catch {
                guard mine == generation else { return }
                // Ein Fehler lässt Angekommenes stehen; die Frage geht aber nie wieder mit.
                messages.markLocalOnly(questionID)
                if let id = replyID { messages.markLocalOnly(id) } else { messages.append(ChatMessage(role: .coach, text: fallback(), localOnly: true)) }
                finish()
            }
        }
    }

    /// Bricht die laufende Antwort ab. Was schon da ist, bleibt; die Frage geht in keiner späteren Anfrage mehr mit.
    func cancel(question questionID: ChatMessage.ID? = nil) {
        guard isBusy else { return }
        let partial = streamingID
        cancelSilently()
        if let questionID { messages.markLocalOnly(questionID) }
        if let partial { messages.markLocalOnly(partial) } else { messages.append(ChatMessage(role: .coach, text: Self.cancelledNote, localOnly: true)) }
    }

    /// Neues oder anderes Gespräch: nichts läuft weiter.
    func reset(to messages: [ChatMessage] = []) {
        cancelSilently()
        self.messages = messages
    }

    private func cancelSilently() {
        generation += 1
        task?.cancel()
        task = nil
        finish()
    }

    private func finish() {
        phase = .idle
        streamingID = nil
    }
}

extension Array where Element == ChatMessage {
    /// Markiert eine Nachricht als nur lokal, damit sie in keiner späteren Online-Anfrage auftaucht.
    mutating func markLocalOnly(_ id: ChatMessage.ID) {
        guard let index = firstIndex(where: { $0.id == id }) else { return }
        self[index].localOnly = true
    }
}
