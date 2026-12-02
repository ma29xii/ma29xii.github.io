import XCTest
@testable import Forma

/// Streaming-Logik des Coach-Chats: Strom lesen, Zustand führen, Markdown und Vorlesetext.
final class CoachStreamingTests: XCTestCase {
    // MARK: Strom-Decoder

    func testDecoderReadsTextDeltas() {
        let line = #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hallo "}}"#
        XCTAssertEqual(CoachStreamDecoder.event(forLine: line), .text("Hallo "))
    }

    func testDecoderIgnoresThinkingPingsAndEventLines() {
        let thinking = #"data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"hm"}}"#
        XCTAssertNil(CoachStreamDecoder.event(forLine: thinking))
        XCTAssertNil(CoachStreamDecoder.event(forLine: #"data: {"type":"ping"}"#))
        XCTAssertNil(CoachStreamDecoder.event(forLine: "event: content_block_delta"))
        XCTAssertNil(CoachStreamDecoder.event(forLine: "data: kein json"))
    }

    func testDecoderEndAndFailure() {
        XCTAssertEqual(CoachStreamDecoder.event(forLine: #"data: {"type":"message_stop"}"#), .done)
        XCTAssertEqual(CoachStreamDecoder.event(forLine: #"data: {"type":"error","error":{"type":"overloaded_error"}}"#), .failure)
        XCTAssertEqual(CoachStreamDecoder.event(forLine: #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"}}"#), .failure)
        XCTAssertNil(CoachStreamDecoder.event(forLine: #"data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}"#))
    }

    // MARK: Wortweise Ausgabe

    func testWordsKeepTextIntactIncludingLineBreaks() {
        let text = "Hallo Welt,\n\n- eins\n- zwei  drei"
        let words = PacedCoachReplySource.words(in: text)
        XCTAssertEqual(words.joined(), text)
        XCTAssertEqual(words.first, "Hallo ")
        XCTAssertTrue(PacedCoachReplySource.words(in: "").isEmpty)
    }

    // MARK: Chat-Zustand

    @MainActor
    private func ask(_ model: CoachChatModel, chunks: [String], failure: (any Error)? = nil, localOnly: Bool = false,
                     onFinish: @escaping (ChatMessage) -> Void = { _ in }) -> ChatMessage {
        let question = ChatMessage(role: .user, text: "Frage", localOnly: localOnly)
        model.messages.append(question)
        let source = ScriptedCoachReplySource(chunks: chunks, failure: failure)
        let stream = source.reply(to: CoachReplyRequest(question: "Frage", history: model.messages, context: "", personal: ""))
        model.respond(to: question.id, from: stream, localOnly: localOnly, fallback: { "Lokal" }, onFinish: onFinish)
        return question
    }

    @MainActor
    private func settle(_ model: CoachChatModel) async {
        for _ in 0..<200 where model.isBusy { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @MainActor
    func testChunksGrowOneCoachMessage() async {
        let model = CoachChatModel()
        var finished: ChatMessage?
        _ = ask(model, chunks: ["Gut ", "geschlafen", "!"], onFinish: { finished = $0 })
        XCTAssertEqual(model.phase, .thinking)
        await settle(model)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.messages.map(\.role), [.user, .coach])
        XCTAssertEqual(model.messages.last?.text, "Gut geschlafen!")
        XCTAssertEqual(finished?.text, "Gut geschlafen!")
        XCTAssertNil(model.streamingID)
        XCTAssertEqual(model.lastReply?.text, "Gut geschlafen!")
    }

    @MainActor
    func testLocalAnswerStaysLocal() async {
        let model = CoachChatModel()
        _ = ask(model, chunks: ["Ja."], localOnly: true)
        await settle(model)
        XCTAssertEqual(model.messages.last?.localOnly, true)
    }

    @MainActor
    func testFailureBeforeFirstTextShowsFallbackAndKeepsQuestionLocal() async {
        let model = CoachChatModel()
        let question = ask(model, chunks: [], failure: CoachProviders.ReplyError.httpStatus(500))
        await settle(model)
        XCTAssertEqual(model.messages.last?.text, "Lokal")
        XCTAssertEqual(model.messages.last?.localOnly, true)
        XCTAssertEqual(model.messages.first(where: { $0.id == question.id })?.localOnly, true)
    }

    @MainActor
    func testFailureAfterTextKeepsPartialAnswerLocal() async {
        let model = CoachChatModel()
        _ = ask(model, chunks: ["Halbe "], failure: CoachProviders.ReplyError.invalidResponse)
        await settle(model)
        XCTAssertEqual(model.messages.count, 2)
        XCTAssertEqual(model.messages.last?.text, "Halbe ")
        XCTAssertEqual(model.messages.last?.localOnly, true)
    }

    @MainActor
    func testCancelWhileThinkingAddsNoteAndStopsLater() async {
        let model = CoachChatModel()
        let question = ChatMessage(role: .user, text: "Frage")
        model.messages.append(question)
        model.respond(to: question.id, from: AsyncThrowingStream { _ in }, localOnly: false, fallback: { "Lokal" })
        XCTAssertTrue(model.isBusy)
        model.cancel(question: question.id)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.messages.last?.text, CoachChatModel.cancelledNote)
        XCTAssertEqual(model.messages.first?.localOnly, true)
    }

    @MainActor
    func testCancelWhileStreamingKeepsWhatArrived() async {
        let model = CoachChatModel()
        let question = ChatMessage(role: .user, text: "Frage")
        model.messages.append(question)
        let stream = ScriptedCoachReplySource(chunks: ["Anfang ", "Ende"], delay: .seconds(5))
            .reply(to: CoachReplyRequest(question: "Frage", history: [], context: "", personal: ""))
        model.respond(to: question.id, from: stream, localOnly: false, fallback: { "Lokal" })
        for _ in 0..<200 where model.phase != .streaming { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(model.phase, .streaming)
        XCTAssertNotNil(model.streamingID)
        model.cancel(question: question.id)
        XCTAssertEqual(model.phase, .idle)
        XCTAssertEqual(model.messages.map(\.text), ["Frage", "Anfang "])
        XCTAssertEqual(model.messages.map(\.localOnly), [true, true])
    }

    @MainActor
    func testCancelWhenIdleDoesNothing() {
        let model = CoachChatModel()
        model.cancel()
        XCTAssertTrue(model.messages.isEmpty)
    }

    @MainActor
    func testNewAnswerReplacesRunningOneWithoutMixingText() async {
        let model = CoachChatModel()
        let first = ChatMessage(role: .user, text: "Eins")
        model.messages.append(first)
        model.respond(to: first.id, from: AsyncThrowingStream { _ in }, localOnly: false, fallback: { "Lokal" })
        _ = ask(model, chunks: ["Zwei"])
        await settle(model)
        XCTAssertEqual(model.messages.last?.text, "Zwei")
        XCTAssertEqual(model.messages.filter { $0.role == .coach }.count, 1)
    }

    // MARK: Markdown

    func testMarkdownBlocks() {
        let text = "# Titel\nErste Zeile\nzweite\n\n- Punkt A\n* Punkt B\n1. Eins\n2) Zwei\n```swift\nlet x = 1\n```\nSchluss"
        XCTAssertEqual(CoachMarkdown.blocks(text), [
            .heading("Titel"), .paragraph("Erste Zeile\nzweite"), .bullet("Punkt A"), .bullet("Punkt B"),
            .numbered("1", "Eins"), .numbered("2", "Zwei"), .code("let x = 1"), .paragraph("Schluss")
        ])
    }

    func testMarkdownHandlesHalfFinishedAnswer() {
        XCTAssertEqual(CoachMarkdown.blocks("Text\n```\nlet a"), [.paragraph("Text"), .code("let a")])
        XCTAssertEqual(CoachMarkdown.blocks("**fet"), [.paragraph("**fet")])
        XCTAssertTrue(CoachMarkdown.blocks("").isEmpty)
    }

    // MARK: Vorlesetext

    func testSpeechTextDropsMarkdownSymbols() {
        let text = "## Tipp\n**Schlaf** früher:\n- trink *Wasser*\n1. geh `ins` Bett\n[Mehr](https://example.com)"
        XCTAssertEqual(CoachSpeaker.plainText(text), "Tipp\nSchlaf früher:\ntrink Wasser\ngeh ins Bett\nMehr")
    }

    // MARK: Coach-Aufruf ohne Reiter

    @MainActor
    func testOpeningCoachShowsChatWithoutChangingTab() {
        let app = AppState(isDemo: true)
        app.selectTab(.health)
        app.openCoach(with: "Hallo")
        XCTAssertTrue(app.showCoach)
        XCTAssertEqual(app.selectedTab, .health)
    }
}
