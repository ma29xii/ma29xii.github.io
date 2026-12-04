import SwiftData
import SwiftUI

/// Maße des Docks an einer Stelle. Pille, Tab-Kapsel und „+“ sind gleich hoch, die Pille ist so breit wie die Zeile darunter.
enum DockMetrics {
    static let pillHeight: CGFloat = 44
    static let plusSize: CGFloat = pillHeight
    static let tabWidth: CGFloat = 48
    static let inset: CGFloat = 2
    /// Die Tab-Kapsel ist so hoch wie Pille und „+“.
    static let tabHeight: CGFloat = pillHeight - inset * 2
    static let iconSize: CGFloat = 19
    static let gap: CGFloat = 8
    /// Abstand der Zeile zum unteren Rand (über der Home-Anzeige).
    static let bottomPadding: CGFloat = Space.s2
    static let panelCornerRadius: CGFloat = 28
    static let panelMinWidth: CGFloat = 280
    static let panelMaxWidth: CGFloat = 340

    static func tabsWidth(count: Int) -> CGFloat { CGFloat(count) * tabWidth + inset * 2 }
    /// Zeile aus Tab-Kapsel und „+“; die Pille darüber ist genauso breit.
    static func rowWidth(tabs: Int) -> CGFloat { tabsWidth(count: tabs) + gap + plusSize }

    /// Höhe des Docks unter den Seiten: Zeile, Abstand und, solange sie sichtbar ist, die Pille darüber.
    static func dockHeight(pillVisible: Bool) -> CGFloat {
        pillHeight + bottomPadding + (pillVisible ? pillHeight + gap : 0)
    }

    /// Der Tab unter einem Finger in der Kapsel (für Hin-und-her-Wischen). Außerhalb wird an den Rand geklemmt.
    nonisolated static func tabIndex(atX x: CGFloat, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let index = Int(((x - inset) / tabWidth).rounded(.down))
        return min(max(index, 0), count - 1)
    }
}

/// Die einzige Leiste unten: mittig eine Kapsel aus Liquid Glass mit den Tabs, daneben das runde „+“, darüber die
/// Pille „Frag den Coach“. Gewischt wird nur über die Kapsel (die Seiten selbst wischen nicht). Die Pille blendet sich
/// beim Scrollen aus (`coachPillVisible`), die Zeile bleibt stehen. Das „+“-Menü zeichnet die Wurzel (`DockPlusLayer`).
struct FormaDock: View {
    let selected: AppTab
    let coachVisible: Bool
    @Binding var plusOpen: Bool
    let namespace: Namespace.ID
    let onSelect: (AppTab) -> Void
    let onOpen: () -> Void
    let onAction: (QuickAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Namespace private var glass
    private var highContrast: Bool { contrast == .increased }

    static let tabs: [(tab: AppTab, title: String, icon: String, id: String)] = [
        (.today, "Today", "circle.circle", "tab.today"),
        (.food, "Food", "fork.knife", "tab.food"),
        (.training, "Training", "dumbbell", "tab.training"),
        (.health, "Health", "heart", "tab.health"),
    ]

    var body: some View {
        GlassEffectContainer(spacing: DockMetrics.gap) {
            VStack(spacing: DockMetrics.gap) {
                if coachVisible {
                    // Auch Aktionen aus dem Langdruck der Pille zählen für das „+“-Menü.
                    CoachAskPill(namespace: namespace, onOpen: onOpen, onAction: { action in
                        PlusUsage.record(action)
                        onAction(action)
                    })
                    .frame(width: DockMetrics.rowWidth(tabs: Self.tabs.count), height: DockMetrics.pillHeight)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("pill", in: glass)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                HStack(spacing: DockMetrics.gap) {
                    tabBar
                    plusButton
                }
            }
        }
        // Die Leiste hat feste Höhe: Die Schrift der Pille wächst bis „xxxLarge“, darüber bleibt sie dort stehen.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity)
        .padding(.bottom, DockMetrics.bottomPadding)
        // Der Inset behält immer die Höhe mit Pille: Blendet sich die Pille beim Scrollen aus, ändert sich das Layout der Seiten nicht.
        .frame(height: DockMetrics.dockHeight(pillVisible: true), alignment: .bottom)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: coachVisible)
        .onChange(of: selected) { plusOpen = false }
    }

    private var tabBar: some View {
        let width = DockMetrics.tabsWidth(count: Self.tabs.count)
        return HStack(spacing: 0) {
            ForEach(Self.tabs, id: \.id) { item in
                let isSelected = item.tab == selected
                Button { choose(item.tab) } label: {
                    Image(systemName: item.icon)
                        .symbolVariant(isSelected ? .fill : .none)
                        .font(.system(size: DockMetrics.iconSize, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                        // Die Tippfläche ist so hoch wie die Kapsel (44 pt), nicht nur die helle Markierung.
                        .frame(width: DockMetrics.tabWidth, height: DockMetrics.pillHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                .accessibilityIdentifier(item.id)
            }
        }
        .background(alignment: .leading) {
            // Die helle Kapsel folgt dem gewählten Tab und gleitet beim Wischen mit.
            // Akzentton plus heller Rand: im dunklen wie im hellen Modus klar von der Glasfläche abgesetzt,
            // bei „Kontrast erhöhen“ noch deutlicher. Das Glas der Kapsel selbst bleibt unverändert.
            Capsule().fill(Theme.accent.opacity(highContrast ? 0.55 : 0.34))
                .overlay { Capsule().strokeBorder(Color.primary.opacity(highContrast ? 0.85 : 0.32), lineWidth: highContrast ? 1.5 : 1) }
                .frame(width: DockMetrics.tabWidth - 4, height: DockMetrics.tabHeight)
                .frame(width: DockMetrics.tabWidth)
                .offset(x: CGFloat(index(of: selected)) * DockMetrics.tabWidth)
                .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2), value: selected)
        }
        .padding(.horizontal, DockMetrics.inset)
        .frame(width: width, height: DockMetrics.pillHeight)
        .glassEffect(.regular.interactive(), in: .capsule)
        .glassEffectID("tabs", in: glass)
        .highPriorityGesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    let tab = Self.tabs[DockMetrics.tabIndex(atX: value.location.x, count: Self.tabs.count)].tab
                    if tab != selected { choose(tab) }
                })
        // VoiceOver: Wischen ersetzt durch „Nächster/Voriger Tab“ (die Tabs sind außerdem einzeln erreichbar).
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation")
        .accessibilityAction(named: "Nächster Tab") { step(1) }
        .accessibilityAction(named: "Voriger Tab") { step(-1) }
    }

    private var plusButton: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2)) { plusOpen.toggle() }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: DockMetrics.iconSize, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .rotationEffect(.degrees(plusOpen ? 45 : 0))
                .frame(width: DockMetrics.plusSize, height: DockMetrics.plusSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .glassEffectID("plus", in: glass)
        .accessibilityLabel("Schnellaktionen")
        .accessibilityValue(plusOpen ? "geöffnet" : "geschlossen")
        .accessibilityIdentifier("dock.plus")
    }

    private func index(of tab: AppTab) -> Int { Self.tabs.firstIndex { $0.tab == tab } ?? 0 }

    private func step(_ delta: Int) {
        let next = index(of: selected) + delta
        guard Self.tabs.indices.contains(next) else { return }
        choose(Self.tabs[next].tab)
    }

    private func choose(_ tab: AppTab) {
        guard tab != selected else { return }
        plusOpen = false
        onSelect(tab)
    }
}

/// Das „+“-Menü, gezeichnet von der Wurzel außerhalb des Dock-Insets: ein Liquid-Glass-Feld, das rechts unten aus dem „+“
/// aufpoppt, mit einem Schleier dahinter. Ein Tipp daneben schließt zuverlässig. Es zeigt 4 bis 5 Aktionen (`PlusUsage`);
/// „Mehr“ klappt den Rest und den Rückblick auf, bei Bedarf scrollend.
struct DockPlusLayer: View {
    let isOpen: Bool
    let pillVisible: Bool
    let close: () -> Void
    let onAction: (QuickAction) -> Void
    let onReview: (PeriodReview.Span) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var weights: [FoodWeightEntry]
    @Query private var meals: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var sessions: [WorkoutSession]
    @State private var more = false

    init(isOpen: Bool, pillVisible: Bool, close: @escaping () -> Void, onAction: @escaping (QuickAction) -> Void,
         onReview: @escaping (PeriodReview.Span) -> Void) {
        self.isOpen = isOpen
        self.pillVisible = pillVisible
        self.close = close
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
        ZStack(alignment: .bottomTrailing) {
            if isOpen {
                // Schleier über den ganzen Bildschirm: fängt jeden Tipp neben dem Feld ab.
                Color.black.opacity(0.22)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .transition(.opacity)
                    .accessibilityHidden(true)
                panel
                    .padding(.trailing, Space.page)
                    .padding(.top, Space.s6)
                    // Über der Dock-Zeile; ist die Pille sichtbar, liegt das Feld über ihr.
                    .padding(.bottom, DockMetrics.dockHeight(pillVisible: pillVisible) + DockMetrics.gap)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.3, anchor: .bottomTrailing).combined(with: .opacity))
            }
        }
        .onChange(of: isOpen) { _, open in if !open { more = false } }
    }

    private var panel: some View {
        let day = day
        let shown = PlusUsage.shown(counts: PlusUsage.counts(), fallback: PillPlusRules.actions(for: day))
        return ViewThatFits(in: .vertical) {
            rows(shown: shown, day: day)
            ScrollView { rows(shown: shown, day: day) }
        }
        .frame(minWidth: DockMetrics.panelMinWidth, maxWidth: DockMetrics.panelMaxWidth)
        .glassEffect(.regular, in: .rect(cornerRadius: DockMetrics.panelCornerRadius))
        // Große Schrift darf das Feld nicht sprengen.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Schnellaktionen")
        .accessibilityAddTraits(.isModal)
        // VoiceOver-Zweifingerwischen „Z“ schließt das Menü.
        .accessibilityAction(.escape, close)
    }

    private func rows(shown: [QuickAction], day: NextActionRules.Day) -> some View {
        VStack(spacing: 0) {
            ForEach(shown) { action in
                row(NextActionRules.title(for: action, day: day), action.systemImage, id: action.accessibilityID) { onAction(action) }
            }
            if more {
                ForEach(PlusUsage.rest(excluding: shown)) { action in
                    row(action.title, action.systemImage, id: action.accessibilityID) { onAction(action) }
                }
                ForEach(PeriodReview.Span.allCases, id: \.self) { span in
                    row("Rückblick: " + span.menuTitle, "calendar", id: "dock.review." + span.rawValue) { onReview(span) }
                }
            }
            row(more ? "Weniger" : "Mehr", more ? "chevron.up" : "ellipsis", id: "dock.more") {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { more.toggle() }
            }
            .foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, Space.s2)
    }

    private func row(_ title: String, _ icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Space.s3) {
                Image(systemName: icon).frame(width: 24)
                Text(title).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .font(.system(.body, weight: .medium))
            .padding(.horizontal, Space.s4)
            .padding(.vertical, Space.s2)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
