import Foundation

/// Alles, was eine Antwort für die nächste Frage braucht.
struct CoachReplyRequest: Sendable {
    var question: String
    var history: [ChatMessage]
    /// Tageswerte, die zur Frage gehören.
    var context: String
    var personal: String
    var images: [Data] = []
}

/// Eine Antwortquelle liefert den Text als Strom kleiner Stücke. Fehler kommen im Strom an.
@MainActor
protocol CoachReplySource {
    func reply(to request: CoachReplyRequest) -> AsyncThrowingStream<String, any Error>
}

/// Der Online-Coach (Anthropic, mit OpenAI als Rückfall) über `CoachProviders`.
struct LiveCoachReplySource: CoachReplySource {
    func reply(to request: CoachReplyRequest) -> AsyncThrowingStream<String, any Error> {
        CoachProviders.replyStream(
            context: request.context, history: request.history, images: request.images, personal: request.personal
        )
    }
}

/// Fertiger Text, Wort für Wort ausgegeben: lokale Antworten und Rückfälle ohne echten Strom.
struct PacedCoachReplySource: CoachReplySource {
    let text: String
    var delay: Duration = .milliseconds(22)

    func reply(to request: CoachReplyRequest) -> AsyncThrowingStream<String, any Error> {
        Self.stream(text, delay: delay)
    }

    nonisolated static func stream(_ text: String, delay: Duration = .milliseconds(22)) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                for word in words(in: text) {
                    if Task.isCancelled { break }
                    continuation.yield(word)
                    try? await Task.sleep(for: delay)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Wörter samt folgendem Leerraum, damit Zeilenumbrüche erhalten bleiben. Zusammengesetzt ergibt es den Originaltext.
    nonisolated static func words(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inSpace = false
        for character in text {
            let space = character.isWhitespace
            if inSpace && !space { result.append(current); current = "" }
            inSpace = space
            current.append(character)
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

/// Vorgegebene Stücke mit optionalem Fehler am Ende: für Tests und Vorschauen, ohne Netz.
struct ScriptedCoachReplySource: CoachReplySource {
    let chunks: [String]
    var failure: (any Error)?
    var delay: Duration = .zero

    func reply(to request: CoachReplyRequest) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                for chunk in chunks {
                    if Task.isCancelled { break }
                    continuation.yield(chunk)
                    try? await Task.sleep(for: delay)
                }
                continuation.finish(throwing: failure)
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
