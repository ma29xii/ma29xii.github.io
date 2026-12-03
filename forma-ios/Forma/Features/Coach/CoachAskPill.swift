import SwiftUI

/// Die Aktionen hinter dem „+“ neben dem Health-Tab: 4 bis 6, nach Uhrzeit und Tageszustand. Reine Regeln, testbar.
enum PillPlusRules {
    static let minActions = 4
    static let maxActions = 6

    static func actions(for day: NextActionRules.Day) -> [QuickAction] {
        var result: [QuickAction] = []
        if day.hour < 11 {
            if !day.hasWeight { result.append(.weight) }
            if !day.hasMeal { result.append(.track) }
        }
        if day.trainedToday { result.append(.track) }
        if day.hour >= 19 || day.hour < 4 { result.append(.sleepPlan) }
        // Feste Auswahl zum Auffüllen, damit es nie weniger als vier sind.
        result += [.water, .caffeine, .mood, .track, .weight, .sleepPlan]
        var seen = Set<QuickAction>()
        return Array(result.filter { seen.insert($0).inserted }.prefix(maxActions))
    }
}

/// Die Eingabe-Pille „Frag den Coach“ im Dock, einzeilig und klein. Tippen öffnet den Chat im Vollbild, mit Zoom aus der Pille.
/// Langes Drücken zeigt die Schnellaktionen als Abkürzung; das runde „+“ neben der Tab-Kapsel (`DockPlusLayer`) zeigt die Aktionen, die du wirklich benutzt.
struct CoachAskPill: View {
    static let sourceID = "dock.coach"

    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onAction: (QuickAction) -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Space.s1) {
                Image(systemName: "sparkles")
                Text("Frag den Coach")
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .font(.system(.subheadline, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, Space.s3)
            .frame(maxWidth: .infinity, minHeight: DockMetrics.pillHeight)
            .contentShape(Capsule())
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
