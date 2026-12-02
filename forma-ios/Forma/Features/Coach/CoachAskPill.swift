import SwiftData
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

/// Die Aktionen hinter dem „+“ in der Pille: 4 bis 6, nach Uhrzeit und Tageszustand. Reine Regeln, testbar.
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

/// Die Eingabe-Pille „Frag den Coach“ in der Tab-Leiste, einzeilig mit „+“ rechts. Tippen öffnet den Chat im Vollbild,
/// mit Zoom aus der Pille. Das „+“ zeigt die Aktionen der Stunde und „Mehr“; Langes Drücken auf die Pille bleibt als Abkürzung.
struct CoachAskPill: View {
    static let sourceID = "dock.coach"

    let namespace: Namespace.ID
    let onOpen: () -> Void
    let onAction: (QuickAction) -> Void

    @Query private var weights: [FoodWeightEntry]
    @Query private var meals: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var sessions: [WorkoutSession]

    init(namespace: Namespace.ID, onOpen: @escaping () -> Void, onAction: @escaping (QuickAction) -> Void) {
        self.namespace = namespace
        self.onOpen = onOpen
        self.onAction = onAction
        let start = Calendar.forma.startOfDay(for: .now)
        _weights = Query(filter: #Predicate<FoodWeightEntry> { $0.date >= start })
        _meals = Query(filter: #Predicate<FoodEntry> { $0.date >= start })
        _waters = Query(filter: #Predicate<FoodWaterEntry> { $0.date >= start })
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.start >= start })
    }

    private var day: NextActionRules.Day {
        NextActionRules.Day(
            hour: Calendar.forma.component(.hour, from: .now), hasWeight: !weights.isEmpty, hasMeal: !meals.isEmpty,
            waterMilliliters: waters.reduce(0) { $0 + $1.milliliters }, trainedToday: !sessions.isEmpty)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: Space.s2) {
                    Image(systemName: "sparkles")
                    Text("Frag den Coach")
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .padding(.leading, Space.s3)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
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

            plusMenu
        }
    }

    private var plusMenu: some View {
        let day = day
        return Menu {
            ForEach(PillPlusRules.actions(for: day)) { action in
                Button(NextActionRules.title(for: action, day: day), systemImage: action.systemImage) { onAction(action) }
            }
            Menu("Mehr", systemImage: "ellipsis") {
                Section("Essen") { actions(QuickAction.foodGroup) }
                Section("Körper") { actions(QuickAction.bodyGroup) }
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Schnellaktionen")
        .accessibilityIdentifier("dock.plus")
    }

    private func actions(_ list: [QuickAction]) -> some View {
        ForEach(list) { action in
            Button(action.title, systemImage: action.systemImage) { onAction(action) }
        }
    }
}
