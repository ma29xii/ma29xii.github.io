import SwiftUI

/// Eingabe unten: Foto, Textfeld und rechts ein Knopf, der je nach Lage senden, stoppen oder sprechen heißt.
struct CoachComposer: View {
    @Binding var input: String
    @Binding var attachments: [CoachPhoto]
    @Binding var photosLoading: Bool
    var focus: FocusState<Bool>.Binding
    let isBusy: Bool
    let onSend: () -> Void
    let onStop: () -> Void
    let onVoice: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Action { case send, stop, voice }

    private var action: Action {
        if isBusy { return .stop }
        let empty = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty
        return empty ? .voice : .send
    }

    var body: some View {
        VStack(spacing: Space.s2) {
            CoachPhotoStrip(photos: $attachments)
            HStack(alignment: .bottom, spacing: 0) {
                CoachPhotoButton(photos: $attachments, isLoading: $photosLoading)
                    .tint(Theme.textPrimary)
                TextField("Frag deinen Coach", text: $input, axis: .vertical)
                    .font(.formaBody)
                    .lineLimit(1...5)
                    .focused(focus)
                    .textFieldStyle(.plain)
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("coach.input")
                actionButton
            }
            .padding(.horizontal, Space.s1)
            .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, Space.page)
        }
        .padding(.top, Space.s2)
        .padding(.bottom, Space.s3)
    }

    private var actionButton: some View {
        Button(action: perform) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(action == .voice ? Theme.textPrimary : Theme.onSelection)
                .frame(width: 34, height: 34)
                .background(Circle().fill(action == .voice ? Theme.cardRaised : Theme.selection))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == .send && photosLoading)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: action)
        .accessibilityLabel(label)
        .accessibilityIdentifier(action == .send ? "coach.send" : "coach.action")
    }

    private func perform() {
        switch action {
        case .send: onSend()
        case .stop: onStop()
        case .voice: onVoice()
        }
    }

    private var symbol: String {
        switch action {
        case .send: "arrow.up"
        case .stop: "stop.fill"
        case .voice: "waveform"
        }
    }

    private var label: String {
        switch action {
        case .send: "Senden"
        case .stop: "Antwort stoppen"
        case .voice: "Coach anrufen"
        }
    }
}
