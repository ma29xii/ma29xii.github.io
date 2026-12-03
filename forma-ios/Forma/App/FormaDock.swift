import SwiftData
import SwiftUI

/// Maße des Docks an einer Stelle. Pille und „+“ sind gleich hoch, die Pille ist so breit wie die Zeile darunter.
enum DockMetrics {
    static let pillHeight: CGFloat = 36
    static let plusSize: CGFloat = pillHeight
    static let tabWidth: CGFloat = 44
    static let tabHeight: CGFloat = 40
    static let inset: CGFloat = 2
    static let iconSize: CGFloat = 17
    static let gap: CGFloat = 8

    static func tabsWidth(count: Int) -> CGFloat { CGFloat(count) * tabWidth + inset * 2 }
    /// Zeile aus Tab-Kapsel und „+“; die Pille darüber ist genauso breit.
    static func rowWidth(tabs: Int) -> CGFloat { tabsWidth(count: tabs) + gap + plusSize }
}

/// Eigene Mini-Leiste statt der System-Tableiste (deren Breite und Größe sich nicht einstellen lassen): mittig
/// eine schmale Kapsel mit den Tabs, direkt daneben das runde „+“, darüber die kleine Pille „Frag den Coach“.
/// Die Pille blendet sich beim Scrollen aus (`coachPillVisible`), die Zeile bleibt stehen.
struct FormaDock: View {
    let selected: AppTab
    let coachVisible: Bool
    let namespace: Namespace.ID
    let onSelect: (AppTab) -> Void
    let onOpen: () -> Void
    let onAction: (QuickAction) -> Void
    let onReview: (PeriodReview.Span) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let tabs: [(tab: AppTab, title: String, icon: String, id: String)] = [
        (.today, "Today", "circle.circle", "tab.today"),
        (.food, "Food", "fork.knife", "tab.food"),
        (.health, "Health", "heart", "tab.health"),
    ]

    var body: some View {
        GlassEffectContainer(spacing: DockMetrics.gap) {
            VStack(spacing: DockMetrics.gap) {
                if coachVisible {
                    CoachAskPill(namespace: namespace, onOpen: onOpen, onAction: onAction)
                        .frame(width: DockMetrics.rowWidth(tabs: Self.tabs.count), height: DockMetrics.pillHeight)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                HStack(spacing: DockMetrics.gap) {
                    tabBar
                    DockPlusButton(onAction: onAction, onReview: onReview)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, Space.s2)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: coachVisible)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Self.tabs, id: \.id) { item in
                let isSelected = item.tab == selected
                Button { onSelect(item.tab) } label: {
                    Image(systemName: item.icon)
                        .symbolVariant(isSelected ? .fill : .none)
                        .font(.system(size: DockMetrics.iconSize, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                        .frame(width: DockMetrics.tabWidth, height: DockMetrics.tabHeight)
                        .background { if isSelected { Capsule().fill(Color.white.opacity(0.14)) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                .accessibilityIdentifier(item.id)
            }
        }
        .padding(DockMetrics.inset)
        .glassEffect(.regular, in: .capsule)
    }
}

/// Das „+“ als runder Knopf direkt neben dem Health-Tab, so hoch wie die Pille: Aktionen der Stunde (4 bis 6), „Mehr“ und Rückblick.
struct DockPlusButton: View {
    let onAction: (QuickAction) -> Void
    let onReview: (PeriodReview.Span) -> Void

    @Query private var weights: [FoodWeightEntry]
    @Query private var meals: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var sessions: [WorkoutSession]

    init(onAction: @escaping (QuickAction) -> Void, onReview: @escaping (PeriodReview.Span) -> Void) {
        self.onAction = onAction
        self.onReview = onReview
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
        let day = day
        Menu {
            ForEach(PillPlusRules.actions(for: day)) { action in
                Button(NextActionRules.title(for: action, day: day), systemImage: action.systemImage) { onAction(action) }
            }
            Menu("Mehr", systemImage: "ellipsis") {
                Section("Essen") { group(QuickAction.foodGroup) }
                Section("Körper") { group(QuickAction.bodyGroup) }
                Menu("Rückblick", systemImage: "calendar") {
                    ForEach(PeriodReview.Span.allCases, id: \.self) { span in
                        Button(span.menuTitle) { onReview(span) }
                    }
                }
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: DockMetrics.iconSize, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: DockMetrics.plusSize, height: DockMetrics.plusSize)
                .glassEffect(.regular.interactive(), in: .circle)
                .contentShape(Circle())
        }
        .accessibilityLabel("Schnellaktionen")
        .accessibilityIdentifier("dock.plus")
    }

    private func group(_ list: [QuickAction]) -> some View {
        ForEach(list) { action in
            Button(action.title, systemImage: action.systemImage) { onAction(action) }
        }
    }
}
