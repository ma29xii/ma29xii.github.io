import SwiftData
import SwiftUI
import UIKit

/// Einkaufsgang für Gang: je Warengruppe ein Schritt, in der Reihenfolge, in der man durch den Laden geht.
enum FoodShoppingSteps {
    struct Step: Identifiable, Equatable, Sendable {
        let group: ShoppingGroup
        let lines: [ShoppingLine]
        var id: Int { group.rawValue }
        var openCount: Int { lines.filter { !$0.bought }.count }
    }

    nonisolated static func steps(from lines: [ShoppingLine]) -> [Step] {
        ShoppingGroup.allCases.compactMap { group in
            let inGroup = lines.filter { $0.group == group }
            return inGroup.isEmpty ? nil : Step(group: group, lines: inGroup)
        }
    }

    /// Der erste Gang, in dem noch etwas fehlt; sind alle erledigt, der erste.
    nonisolated static func firstOpen(_ steps: [Step]) -> Int {
        steps.firstIndex { $0.openCount > 0 } ?? 0
    }
}

/// Führt durch die Einkaufsliste: ein Gang pro Seite, Artikel abhaken, weiter zum nächsten Gang.
struct FoodShoppingGuide: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [FoodPlanItem]
    @State private var index: Int?
    @State private var saveError = false
    @ScaledMetric(relativeTo: .title2) private var checkSize: CGFloat = 26

    init() {
        let from = Calendar.forma.date(byAdding: .day, value: -7, to: Calendar.forma.startOfDay(for: .now)) ?? .distantPast
        _items = Query(filter: #Predicate<FoodPlanItem> { $0.day >= from }, sort: \FoodPlanItem.createdAt)
    }

    var body: some View {
        let lines = FoodPlanLogic.shoppingLines(from: items.compactMap { $0.entry }, today: .now)
        let steps = FoodShoppingSteps.steps(from: lines)
        let current = min(index ?? FoodShoppingSteps.firstOpen(steps), max(steps.count - 1, 0))
        NavigationStack {
            Group {
                if steps.isEmpty {
                    ContentUnavailableView("Nichts zu kaufen", systemImage: "cart",
                                           description: Text("Plane Mahlzeiten, dann entsteht hier deine Liste."))
                } else {
                    stepList(steps[current], position: current, total: steps.count)
                }
            }
            .formaScreen()
            .navigationTitle("Einkaufen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Schließen")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !steps.isEmpty { controls(current: current, total: steps.count) }
            }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Das Häkchen konnte nicht gespeichert werden. Versuch es noch einmal.")
            }
        }
    }

    private func stepList(_ step: FoodShoppingSteps.Step, position: Int, total: Int) -> some View {
        List {
            Section {
                ForEach(step.lines) { line in row(line) }
            } header: {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text("Gang \(position + 1) von \(total)").formaLabelStyle()
                    Text(step.group.title)
                        .font(.formaTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .textCase(nil)
                }
                .padding(.bottom, Space.s2)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            } footer: {
                Text(step.openCount == 0 ? "In diesem Gang ist alles im Korb." : "Noch \(step.openCount) offen.")
            }
            .listRowBackground(Theme.card)
        }
    }

    private func row(_ line: ShoppingLine) -> some View {
        Button { toggle(line) } label: {
            HStack(spacing: Space.s3) {
                Image(systemName: line.bought ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: checkSize))
                    .foregroundStyle(line.bought ? Theme.accent : Theme.textTertiary)
                    .accessibilityHidden(true)
                Text(line.name)
                    .font(.formaRowTitle)
                    .strikethrough(line.bought)
                    .lineLimit(2)
                Spacer(minLength: Space.s2)
                Text(line.quantity.text).font(.formaValue).foregroundStyle(Theme.textSecondary)
            }
            .frame(minHeight: 56)
            .opacity(line.bought ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(line.name), \(line.quantity.text)")
        .accessibilityValue(line.bought ? "Im Korb" : "Offen")
        .accessibilityHint("Zum Abhaken doppeltippen")
        .accessibilityIdentifier("shopping.guide.row")
    }

    private func controls(current: Int, total: Int) -> some View {
        let last = current >= total - 1
        return HStack(spacing: Space.s3) {
            if current > 0 {
                Button { index = current - 1 } label: {
                    Text("Zurück").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier("shopping.guide.back")
            }
            Button {
                if last { dismiss() } else { index = current + 1 }
            } label: {
                Text(last ? "Fertig" : "Nächster Gang").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier("shopping.guide.next")
        }
        .padding(.horizontal, Space.page)
        .padding(.bottom, Space.s2)
    }

    private func toggle(_ line: ShoppingLine) {
        let ids = Set(line.entryIDs)
        let target = !line.bought
        do {
            try FoodEntry.saveChange(in: context) {
                for item in items where ids.contains(item.uid) { item.bought = target }
            }
        } catch { saveError = true }
    }
}

/// „Wann gehst du einkaufen?“: Tag und Uhrzeit wählen, dann kommt wöchentlich die Erinnerung.
struct FoodShoppingReminderSection: View {
    @AppStorage(FoodShoppingReminder.enabledKey) private var enabled = false
    @AppStorage(FoodShoppingReminder.weekdayKey) private var weekday = FoodShoppingReminder.defaultWeekday
    @AppStorage(FoodShoppingReminder.minutesKey) private var minutes = FoodShoppingReminder.defaultMinutes
    @Environment(AppState.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var denied = false

    var body: some View {
        Section {
            Toggle("Wann gehst du einkaufen?", isOn: $enabled)
                .frame(minHeight: 44)
                .accessibilityIdentifier("shopping.reminder")
            if enabled {
                Picker("Tag", selection: Binding(get: { FoodShoppingReminder.clampWeekday(weekday) }, set: { weekday = $0 })) {
                    ForEach(FoodShoppingReminder.weekdays, id: \.day) { Text($0.name).tag($0.day) }
                }
                .frame(minHeight: 44)
                DatePicker("Uhrzeit", selection: timeBinding, displayedComponents: .hourAndMinute)
                    .frame(minHeight: 44)
            }
            if denied {
                VStack(alignment: .leading, spacing: Space.s2) {
                    Text("In den iOS-Einstellungen Mitteilungen erlauben.")
                        .font(.formaBody)
                        .foregroundStyle(Theme.textSecondary)
                    Button("Einstellungen öffnen") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("shopping.reminder.settings")
                }
            }
        } header: {
            Text("Erinnerung").formaLabelStyle()
        }
        .listRowBackground(Theme.card)
        .onChange(of: enabled) { _, on in
            if on { denied = false }
            reschedule(askPermission: on)
        }
        .onChange(of: weekday) { _, _ in reschedule(askPermission: false) }
        .onChange(of: minutes) { _, _ in reschedule(askPermission: false) }
    }

    private var timeBinding: Binding<Date> {
        Binding {
            let clamped = FoodShoppingReminder.clampMinutes(minutes)
            return Calendar.forma.date(bySettingHour: clamped / 60, minute: clamped % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.forma.dateComponents([.hour, .minute], from: $0)
            minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }

    private func reschedule(askPermission: Bool) {
        guard !app.isDemo, !FormaApp.isUITest else { return }
        Task { @MainActor in
            if askPermission, !(await CoachNotifier.requestPermission()) {
                // Ohne Freigabe käme nie eine Erinnerung: Schalter zurück und Hinweis zeigen.
                denied = true
                enabled = false
                return
            }
            await FoodShoppingReminder.refresh(enabled: enabled, weekday: weekday, minutes: minutes)
        }
    }
}
