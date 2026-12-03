import SwiftUI

/// Der Kontext-Chip über der Eingabe: Der Coach weiß, von welcher Seite du kommst. Antippen entfernt ihn.
struct CoachContextChip: View {
    let title: String
    let onRemove: () -> Void

    /// Name der Seite, die hinter dem Coach liegt.
    static func title(for tab: AppTab) -> String {
        switch tab {
        case .today: "Today"
        case .food: "Food"
        case .training: "Training"
        case .health: "Health"
        }
    }

    /// Der Satz, der mit der Frage geht, solange der Chip da ist. Er enthält keine Messwerte.
    static func hint(for tab: AppTab) -> String { "Die Person kommt gerade von der Seite \(title(for: tab))." }

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: Space.s2) {
                Image(systemName: "scope")
                Text("Kontext: \(title)")
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .font(.formaCaptionStrong)
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, Space.s3)
            .frame(minHeight: 44)
            .formaGlass(in: Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.page)
        .accessibilityLabel("Kontext: \(title)")
        .accessibilityHint("Entfernt den Kontext")
        .accessibilityIdentifier("coach.context")
    }
}
