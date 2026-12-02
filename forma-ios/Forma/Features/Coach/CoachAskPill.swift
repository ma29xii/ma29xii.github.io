import SwiftUI

private struct CoachPillAccessory<Pill: View>: ViewModifier {
    let visible: Bool
    @ViewBuilder let pill: () -> Pill

    func body(content: Content) -> some View {
        // `isEnabled:` gibt es erst ab iOS 26.1. Darunter bleibt die Pille immer da.
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: visible, content: pill)
        } else {
            content.tabViewBottomAccessory(content: pill)
        }
    }
}

extension View {
    func coachPillAccessory<Pill: View>(visible: Bool, @ViewBuilder _ pill: @escaping () -> Pill) -> some View {
        modifier(CoachPillAccessory(visible: visible, pill: pill))
    }
}

/// Die Eingabe-Pille „Frag den Coach“ in der Tab-Leiste. Tippen öffnet den Chat im Vollbild, mit Zoom aus der Pille.
/// Langes Drücken zeigt die Schnellaktionen, die früher im Plus-Menü standen.
struct CoachAskPill: View {
    static let sourceID = "dock.coach"

    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onAction: (QuickAction) -> Void

    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Space.s2) {
                Image(systemName: "sparkles")
                Text("Frag den Coach")
                    .lineLimit(1)
                // Eingeklappt sitzt die Pille neben dem Tab, dort bleibt nur Platz für den Text.
                if placement != .inline { Spacer(minLength: 0) }
            }
            .font(.system(.subheadline, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, Space.s4)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Section("Essen") { actions(QuickAction.foodGroup) }
            Section("Körper") { actions(QuickAction.bodyGroup) }
        }
        .matchedTransitionSource(id: Self.sourceID, in: namespace)
        .accessibilityLabel("Frag den Coach")
        .accessibilityHint("Öffnet den Chat. Gedrückt halten zeigt Schnellaktionen.")
        .accessibilityIdentifier("dock.coach")
    }

    private func actions(_ list: [QuickAction]) -> some View {
        ForEach(list) { action in
            Button(action.title, systemImage: action.systemImage) { onAction(action) }
        }
    }
}
