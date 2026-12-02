import SwiftUI

/// Der Anruf im Vollbild: Orb, Zustand in Worten, Laufzeit, Stummschalten und Auflegen.
struct CoachCallView: View {
    let engine: any CoachCallEngine

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Untertitel (erkannter Text) lassen sich abschalten.
    @AppStorage("forma.coach.captions") private var captions = true
    var rim: Color?

    private var title: String {
        switch engine.state {
        case .off: ""
        case .listening: engine.isMuted ? "Stumm" : "Ich höre zu"
        case .thinking: "Ich denke nach"
        case .speaking: "Ich spreche"
        }
    }

    private var subtitle: String {
        switch engine.state {
        case .listening: engine.isMuted ? "Der Coach hört gerade nicht mit." : (engine.transcript.isEmpty || !captions ? "Sprich einfach los." : engine.transcript)
        case .thinking: captions ? engine.transcript : ""
        case .speaking: "Tippe auf die Kugel, um zu unterbrechen."
        case .off: ""
        }
    }

    var body: some View {
        VStack(spacing: Space.s5) {
            header
            Spacer(minLength: 0)
            Button(action: engine.interrupt) {
                CoachOrb(state: engine.state, level: engine.level, size: 300, lastWordAt: engine.lastWordAt,
                         reactedAt: engine.reactedAt, rim: rim)
            }
            .buttonStyle(.plain)
            .coachOrbStyleMenu()
            .disabled(engine.state != .speaking)
            .accessibilityLabel(engine.state == .speaking ? "Unterbrechen" : title)
            VStack(spacing: Space.s2) {
                Text(title).font(.system(.title2, weight: .semibold)).foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.formaBody).foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center).lineLimit(3)
                    .frame(minHeight: 60, alignment: .top)
            }
            .padding(.horizontal, Space.page)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            controls
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.opacity(0.97).ignoresSafeArea())
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: engine.state)
    }

    private var header: some View {
        VStack(spacing: 2) {
            Text("Coach").font(.system(.headline, weight: .semibold)).foregroundStyle(Theme.textPrimary)
            if let start = engine.startedAt {
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
                    .font(.formaCaption.monospacedDigit()).foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.top, Space.s4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Anruf")
        .accessibilityValue(engine.isMuted ? "stumm" : title)
    }

    private var controls: some View {
        HStack(spacing: Space.s6) {
            roundButton(engine.isMuted ? "mic.slash.fill" : "mic.fill", label: engine.isMuted ? "Stumm aufheben" : "Stummschalten",
                        fill: engine.isMuted ? Theme.selection : Theme.cardRaised,
                        symbol: engine.isMuted ? Theme.onSelection : Theme.textPrimary, id: "coach.call.mute",
                        action: engine.toggleMute)
            roundButton(captions ? "captions.bubble.fill" : "captions.bubble", label: captions ? "Untertitel aus" : "Untertitel an",
                        fill: Theme.cardRaised, symbol: Theme.textPrimary, id: "coach.call.captions") { captions.toggle() }
            roundButton("phone.down.fill", label: "Auflegen", fill: Theme.recoveryLow, symbol: .white, id: "coach.call.end",
                        action: engine.end)
        }
        .padding(.bottom, Space.s5)
    }

    private func roundButton(_ icon: String, label: String, fill: Color, symbol: Color, id: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(symbol)
                .frame(width: 68, height: 68)
                .background(Circle().fill(fill))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
