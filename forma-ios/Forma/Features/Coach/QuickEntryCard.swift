import SwiftUI

/// Die Karte unter der Frage: „500 ml Wasser eintragen?“ mit Speichern, Ändern und Verwerfen.
struct QuickEntryCard: View {
    let entry: QuickEntry
    let onSave: () -> Void
    let onChange: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Label(entry.summary, systemImage: entry.systemImage)
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            HStack(spacing: Space.s2) {
                if entry.savesDirectly {
                    Button(action: onSave) {
                        Text("Speichern").fontWeight(.semibold).foregroundStyle(Theme.onSelection)
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier("coach.entry.save")
                    if entry.action != nil {
                        Button("Ändern", action: onChange)
                            .buttonStyle(.glass)
                            .accessibilityIdentifier("coach.entry.change")
                    }
                } else {
                    Button(action: onChange) {
                        Text("Im Tracker eintragen").fontWeight(.semibold).foregroundStyle(Theme.onSelection)
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier("coach.entry.change")
                }
                Spacer(minLength: 0)
                Button(action: onDiscard) {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityLabel("Verwerfen")
            }
        }
        .padding(Space.s4)
        .formaCard(padded: false)
        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
        .accessibilityElement(children: .contain)
    }
}
