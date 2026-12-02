import SwiftUI
import UIKit

/// Eine Nachricht im Chat. Coach-Antworten zeigen Markdown; solange sie wachsen, pulsiert am Ende ein Punkt.
struct CoachBubble: View {
    let message: ChatMessage
    var photos: [CoachPhoto] = []
    var isStreaming = false
    var evidence: [CoachEvidence.Line] = []
    let onSpeak: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.s2) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                if !photos.isEmpty { CoachBubblePhotos(photos: photos) }
                content
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background { bubbleShape }
                    .textSelection(.enabled)
                    .contextMenu {
                        Button("Kopieren", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
                        if !isUser { Button("Vorlesen", systemImage: "speaker.wave.2", action: onSpeak) }
                    }
                    .accessibilityLabel((isUser ? "Du: " : "Coach: ") + CoachSpeaker.plainText(message.text))
                if !isUser, !evidence.isEmpty, !isStreaming { CoachEvidenceChip(lines: evidence) }
            }
            if !isUser { Spacer(minLength: 48) }
        }
    }

    @ViewBuilder private var content: some View {
        if isUser {
            Text(message.text).font(.formaBody).foregroundStyle(Theme.onSelection)
        } else {
            VStack(alignment: .leading, spacing: Space.s2) {
                CoachMarkdownText(text: message.text, color: Theme.textPrimary)
                if isStreaming { StreamingDot(animated: !reduceMotion) }
            }
        }
    }

    private var bubbleShape: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Radius.plate, bottomLeadingRadius: isUser ? Radius.plate : 6,
            bottomTrailingRadius: isUser ? 6 : Radius.plate, topTrailingRadius: Radius.plate, style: .continuous)
        return shape.fill(isUser ? Theme.selection : Theme.card)
            .overlay { if !isUser { shape.strokeBorder(Theme.hairline, lineWidth: 0.75) } }
    }
}

private struct StreamingDot: View {
    let animated: Bool
    @State private var big = false

    var body: some View {
        Circle().fill(Theme.textSecondary)
            .frame(width: 8, height: 8)
            .scaleEffect(big ? 1 : 0.6)
            .opacity(big ? 1 : 0.5)
            .animation(animated ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : nil, value: big)
            .onAppear { big = true }
            .accessibilityHidden(true)
    }
}

/// „Denkt nach“: drei pulsierende Punkte in einer Coach-Blase. Mit „Bewegung reduzieren“ stehen sie still.
struct CoachThinkingBubble: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Radius.plate, bottomLeadingRadius: 6,
            bottomTrailingRadius: Radius.plate, topTrailingRadius: Radius.plate, style: .continuous)
        HStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { i in
                        let wave = reduceMotion ? 0.5 : max(0, sin(t * 4 - Double(i) * 0.8))
                        Circle().fill(Theme.textSecondary)
                            .frame(width: 7, height: 7)
                            .opacity(0.3 + 0.7 * wave)
                            .offset(y: reduceMotion ? 0 : -2 * wave)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 15)
            .background(shape.fill(Theme.card))
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.75))
            Spacer(minLength: 48)
        }
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9, anchor: .bottomLeading)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coach denkt nach")
    }
}
