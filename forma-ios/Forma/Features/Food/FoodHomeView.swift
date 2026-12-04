import SwiftData
import SwiftUI
import UIKit

/// Food-Tab (F8): oben die Ringe („Wie stehe ich heute?“), darunter der Tag in Mahlzeiten mit getrennten
/// erfassten und geplanten kcal, unten die eine Hauptaktion „Essen hinzufügen“.
struct FoodHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @State private var today = Date.now.startOfDay
    /// Gewählter Tag; `nil` heißt heute und folgt dem Datumswechsel.
    @State private var selected: Date?
    @State private var entrance = 0

    var body: some View {
        NavigationStack {
            FoodHomeContent(day: selected ?? today, entrance: entrance) { selected = $0.startOfDay == today ? nil : $0.startOfDay }
                .navigationTitle("Food")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { ProfileButton() }
                }
        }
        .foodSettingsStore()
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in updateDay() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in updateDay() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { updateDay() }
        }
        .onChange(of: app.selectedTab, initial: true) { _, tab in
            if tab == .food, !reduceMotion { entrance += 1 }
        }
    }

    private func updateDay() { today = Date.now.startOfDay }

}

enum FoodHomeRoute: Hashable, Identifiable {
    case water, fasting, weight, plan, shopping, goals
    var id: Self { self }
}

/// Wohin das neue Essen soll: Mahlzeit `nil` wählt nach Uhrzeit, Weg `nil` fragt im Blatt nach.
private struct FoodAddRequest: Identifiable {
    let meal: FoodMeal?
    var method: FoodCaptureMethod?
    var id: String { (meal?.rawValue ?? "any") + (method?.rawValue ?? "") }
}

private struct FoodHomeContent: View {
    let day: Date
    let entrance: Int
    let pickDay: (Date) -> Void
    @Query private var entries: [FoodEntry]
    @Query private var water: [FoodWaterEntry]
    @Query private var planned: [FoodPlanItem]
    @Query private var fasts: [FoodFast]
    @Query private var weights: [FoodWeightEntry]
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @AppStorage("forma.birthYear") private var birthYear = 0
    @AppStorage("forma.sex") private var sex = BiologicalSex.unknown.rawValue
    @AppStorage(FoodSettings.bodyWeightKey) private var weight = 0.0
    @AppStorage(FoodGoal.heightKey) private var height = 0.0
    @AppStorage(FoodSettings.proteinGoalKey) private var proteinGoal = 0.0
    @AppStorage(FoodSettings.carbsGoalKey) private var carbsGoal = 0.0
    @AppStorage(FoodSettings.fatGoalKey) private var fatGoal = 0.0
    @AppStorage(FoodSettings.adaptiveTargetKey) private var adaptiveTarget = 0.0
    @AppStorage(FoodWeekdayGoal.key) private var weekdayOffsets = ""
    @AppStorage(FoodSettings.waterGoalKey) private var waterGoal = FoodSettings.defaultWaterMl
    @AppStorage(MealPlanSettings.mealsKey) private var mealsPerDay = MealPlanSettings.defaultMeals
    @AppStorage(FoodMealReminder.enabledKey) private var mealReminders = false
    @State private var route: FoodHomeRoute?
    @State private var addRequest: FoodAddRequest?
    @State private var editing: FoodEntry?
    @Namespace private var photoZoom
    @State private var templateMeal: FoodMeal?
    @State private var savingTemplate: FoodMeal?
    @State private var templateName = ""
    @State private var barsVisible = false
    @Query(FoodTrainingContext.routineDescriptor) private var routines: [Routine]
    @State private var training = FoodTrainingContext()
    @State private var shortContent = false
    @State private var nothingToCopy: String?
    @State private var hasAnyMeal = false
    @State private var hasAnyPlan = false
    @State private var scroll = FoodScrollState()
    @State private var waterTaps = 0
    @State private var deleteError = false
    @State private var saveError = false

    init(day: Date, entrance: Int, pickDay: @escaping (Date) -> Void) {
        self.day = day
        self.entrance = entrance
        self.pickDay = pickDay
        let end = Calendar.forma.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= day && $0.date < end },
                         sort: \FoodEntry.date, order: .forward)
        _water = Query(filter: #Predicate<FoodWaterEntry> { $0.date >= day && $0.date < end },
                       sort: \FoodWaterEntry.date)
        _planned = Query(filter: #Predicate<FoodPlanItem> { $0.day >= day && $0.day < end && $0.loggedAt == nil })
        // Die Seite braucht nur die laufende Fastenzeit und die letzte Wiegung.
        _fasts = Query(FoodLibrary.newestFasts(limit: 3))
        _weights = Query(FoodLibrary.newestWeights(limit: 1))
    }

    private var goal: FoodGoal {
        // In der Vorschau kommen Profilwerte aus dem getrennten Beispielspeicher (FoodSettings.previewDefaults).
        let measuredToday = hub.today
        let activity = measuredToday.date == day ? measuredToday.activeEnergy : nil
        return FoodGoal.forDay(day, birthYear: birthYear, weight: weight, height: height, sex: sex, activeEnergy: activity)
    }

    /// Ändert sich, wenn die Erinnerung an/aus geht oder eine Mahlzeit ihren ersten Eintrag bekommt.
    private var reminderState: String {
        "\(mealReminders)|" + Set(entries.map(\.mealRaw)).sorted().joined(separator: ",")
    }

    private static func entryID(_ entry: FoodEntry) -> String { "entry-\(String(describing: entry.persistentModelID))" }

    var body: some View {
        let current = goal
        // Ein übernommenes, angepasstes Ziel geht vor der Rechnung aus Profil und Aktivität.
        let baseTarget = adaptiveTarget > 0 ? adaptiveTarget : current.target
        let target = FoodWeekdayGoal.adjusted(baseTarget, on: day, raw: weekdayOffsets, calendar: .forma)
        let macroGoals = FoodMacroGoals.resolve(kcal: target, protein: proteinGoal, carbs: carbsGoal, fat: fatGoal)
        // Eigene Ziele aus „Ziele“ gehen vor; sonst die berechneten aus Gewicht und Kalorienziel.
        let goals = FoodMacroGoals(protein: proteinGoal > 0 ? proteinGoal : current.proteinGrams,
                                   carbs: carbsGoal > 0 ? carbsGoal : current.carbGrams, fat: macroGoals.fat)
        // Trainingsplan nur gelesen: am Trainingstag steigt das Eiweiß-Ziel.
        let trainingRoutine = training.routineName(on: day)
        let proteinTarget = FoodTrainingLink.protein(base: goals.protein, isTrainingDay: trainingRoutine != nil)
        let plannedEntries = planned.compactMap { $0.entry }.filter { !$0.logged }
        let mealRows: [(meal: FoodMeal, row: FoodMealRow)] = entries.map {
            (meal: $0.meal, row: FoodMealRow(id: Self.entryID($0), title: $0.name, kcal: $0.energy, isPlanned: false,
                                             photoFile: $0.photoFile))
        } + plannedEntries.map {
            (meal: $0.meal, row: FoodMealRow(id: "plan-" + $0.id.uuidString, title: $0.product.name,
                                             kcal: $0.kcal, isPlanned: true))
        }
        let sections = FoodMealDay.sections(rows: mealRows, mealsPerDay: mealsPerDay)
        let isToday = Calendar.forma.isDateInToday(day)
        let drunk = water.reduce(0) { $0 + $1.milliliters }
        let waterTarget = FoodSettings.waterRange.contains(waterGoal) ? waterGoal : FoodSettings.defaultWaterMl
        let activeFast = fasts.first { $0.end == nil }

        List {
            VStack(spacing: Space.s4) {
                if hub.isSample { SampleDataBadge() }
                // Der Plan steht vorn; Kalorien und Eiweiß sind eine ruhige Zeile darunter.
                FoodPlanHeader(plannedNames: plannedEntries.map { $0.product.name },
                               trainingTitle: trainingRoutine.map(FoodTrainingLink.title(routine:)), open: { route = $0 })
                Button { route = .goals } label: {
                    FoodDayBrief(energy: FoodSum(entries.map(\.energy)), target: target,
                                 protein: FoodSum(entries.map(\.protein)), proteinGoal: proteinTarget)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Öffnet die Ziele")
                .accessibilityIdentifier("food.hero")
            }
            .id(entrance)
            .formaAppear(index: 0)
            .foodRow(top: Space.s3, bottom: Space.s5)

            if isToday, !hub.isSample, !app.isDemo {
                let steps = FoodOnboarding.steps(hasGoal: proteinGoal > 0 || weight > 0, hasMeal: hasAnyMeal, hasPlan: hasAnyPlan)
                if FoodOnboarding.isActive(steps) {
                    FoodOnboardingView(steps: steps) { kind in
                        switch kind {
                        case .goal: route = .goals
                        case .meal: addRequest = FoodAddRequest(meal: nil)
                        case .plan: route = .plan
                        }
                    }
                    .foodRow(top: 0, bottom: Space.s4)
                }
            }

            if isToday {
                FoodDayStrip(waterMl: drunk, waterTarget: waterTarget,
                             fast: activeFast.map { (start: $0.start, hours: $0.targetHours) },
                             canRemoveWater: !water.isEmpty,
                             addWater: addWater, removeWater: removeWater, open: { route = $0 })
                    .foodRow(top: 0, bottom: Space.s3)
            }

            FoodRepeatChips(day: day, log: repeatEntry)
                .foodRow()

            ForEach(sections) { section in
                FoodMealHeader(section: section, add: { addRequest = FoodAddRequest(meal: section.meal) }) {
                    mealActions(section.meal)
                }
                    .contextMenu { mealActions(section.meal) }
                    .foodRow(top: Space.s5, bottom: Space.s1)
                if section.rows.isEmpty {
                    HStack(spacing: Space.s3) {
                        Button { addRequest = FoodAddRequest(meal: section.meal) } label: {
                            Text("Noch nichts erfasst")
                                .font(.formaBody)
                                .foregroundStyle(Theme.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .buttonStyle(FormaPressStyle(scale: 0.98))
                        .accessibilityHint("Öffnet Essen hinzufügen")
                        Button { copyMeal(section.meal) } label: {
                            Label("Wie gestern", systemImage: "doc.on.doc")
                                .font(.formaCaptionStrong)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(FormaPressStyle(scale: 0.97))
                        .accessibilityHint("Übernimmt \(section.title) von gestern")
                        .accessibilityIdentifier("food.copy." + section.meal.rawValue)
                    }
                    .foodRow()
                } else {
                    ForEach(section.rows) { row in mealRow(row) }
                }
            }

            FoodDayNutrients(entries: entries)
                .foodRow(top: Space.s5, bottom: 0)

            FoodMicroLink(entries: entries)
                .foodRow(top: Space.s2, bottom: 0)

            FoodWeekStrip(day: day, target: target, pick: pickDay)
                .foodRow(top: Space.s5, bottom: 0)

            FoodDayFooter(weightText: weights.first.map { "\(FoodText.number($0.kilograms, digits: 1)) kg" },
                          open: { route = $0 })
                .foodRow(top: Space.s5, bottom: Space.s2)
        }
        .listStyle(.plain)
        .listRowSpacing(0)
        .environment(\.defaultMinListRowHeight, 1)
        .formaScreen()
        .animation(reduceMotion ? nil : FormaMotion.appear, value: mealRows.map { $0.row.id })
        .refreshable { await hub.syncAndNotify(background: false) }
        .sensoryFeedback(trigger: entries.count) { old, new in new > old ? .success : nil }
        .sensoryFeedback(.increase, trigger: waterTaps)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, new in
            if scroll.update(offset: new) { setBars(scroll.visible || shortContent) }
        }
        // Passt der Tag fast auf den Bildschirm, gibt es kaum etwas zu scrollen: das Erfassen-Feld bleibt dann
        // immer stehen. Mit Spielraum, weil das Feld selbst den scrollbaren Bereich vergrößert.
        .onScrollGeometryChange(for: CGFloat.self) {
            $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom - $0.containerSize.height
        } action: { _, range in
            if range < 240, !shortContent { shortContent = true; setBars(true) }
            else if range > 320, shortContent { shortContent = false; setBars(scroll.visible) }
        }
        .safeAreaInset(edge: .bottom) {
            if barsVisible {
                FoodCaptureField { addRequest = FoodAddRequest(meal: nil, method: $0) }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onDisappear { app.coachPillVisible = true }
        .onAppear { training = FoodTrainingContext.load(routines: routines); refreshOnboarding() }
        .task(id: entries.count + planned.count) { refreshOnboarding() }
        .onChange(of: routines.count) { _, _ in training = FoodTrainingContext.load(routines: routines) }
        // Tipp auf die Einkaufs-Erinnerung öffnet die Liste.
        .onChange(of: FoodShoppingRoute.shared.requested, initial: true) { _, requested in
            guard requested else { return }
            FoodShoppingRoute.shared.consume()
            route = .shopping
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .water: FoodWaterView()
            case .fasting: FoodFastingView()
            case .weight: FoodWeightView()
            case .plan: FoodPlanView(standalone: false)
            case .shopping: FoodPlanView(standalone: false, startInShopping: true)
            case .goals: FoodGoalsView(target: target, proteinAuto: current.proteinGrams, carbsAuto: current.carbGrams)
            }
        }
        .task(id: reminderState) {
            guard !app.isDemo, !FormaApp.isUITest, Calendar.forma.isDateInToday(day) else { return }
            await FoodMealReminderCenter.refresh(enabled: mealReminders, logged: Set(entries.map(\.meal)))
        }
        .environment(\.foodLogDay, day)
        .environment(\.foodRemainingKcal, FoodSum(entries.map(\.energy)).remaining(of: target))
        .sheet(item: $addRequest) { request in
            switch request.method {
            case nil: FoodTrackSheet(meal: request.meal)
            case .scan: FoodScanSheet(meal: request.meal)
            case .photo: FoodPhotoSheet(meal: request.meal)
            case .search: FoodScanSheet(startInSearch: true, meal: request.meal)
            }
        }
        .sheet(item: $editing) { entry in
            // Mit Foto wächst das Blatt aus der Karte; ohne Foto gilt die normale Blatt-Animation.
            if entry.photoFile != nil {
                FoodEntryEditSheet(entry: entry)
                    .navigationTransition(.zoom(sourceID: Self.entryID(entry), in: photoZoom))
            } else {
                FoodEntryEditSheet(entry: entry)
            }
        }
        .sheet(item: $templateMeal) { FoodTemplateSheet(meal: $0, day: day) }
        .alert("Als Vorlage sichern", isPresented: Binding(get: { savingTemplate != nil },
                                                          set: { if !$0 { savingTemplate = nil } })) {
            TextField("Name", text: $templateName)
            Button("Sichern") { if let meal = savingTemplate { saveTemplate(meal) } }
            Button("Abbrechen", role: .cancel) {}
        }
        .alert("Gestern war nichts eingetragen", isPresented: Binding(get: { nothingToCopy != nil },
                                                                      set: { if !$0 { nothingToCopy = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Bei \(nothingToCopy ?? "dieser Mahlzeit") gibt es nichts zu übernehmen.")
        }
        .alert("Eintrag konnte nicht gelöscht werden", isPresented: $deleteError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Der Eintrag bleibt im Tagebuch. Versuch es erneut.")
        }
        .alert("Das hat nicht geklappt", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Die Änderung konnte nicht gespeichert werden. Versuch es noch einmal.")
        }
    }

    // MARK: Zeilen

    @ViewBuilder private func mealRow(_ row: FoodMealRow) -> some View {
        if row.isPlanned {
            let plan = planned.first { "plan-" + $0.uid.uuidString == row.id }
            Button { if let plan { confirm(plan) } } label: { FoodMealRowView(row: row) }
                .buttonStyle(FormaPressStyle(scale: 0.98))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Geplant: \(row.title)")
                .accessibilityValue(spoken(row))
                .accessibilityHint("Trägt es als gegessen ein")
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("food.planned")
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) { if let plan { remove(plan) } } label: {
                        Label("Aus Plan nehmen", systemImage: "trash")
                    }
                }
                .transition(.opacity)
                .foodRow(top: Space.s1, bottom: Space.s1)
        } else {
            let entry = entries.first { Self.entryID($0) == row.id }
            Button { editing = entry } label: { FoodMealRowView(row: row) }
                .buttonStyle(FormaPressStyle(scale: 0.98))
                .matchedTransitionSource(id: row.id, in: photoZoom)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.title)
                .accessibilityHint("Menge ändern")
                .accessibilityAddTraits(.isButton)
                .accessibilityValue(spoken(row))
                .accessibilityIdentifier("food.entry")
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) { if let entry { delete(entry) } } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) { if let entry { delete(entry) } } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
                .accessibilityAction(named: Text("Löschen")) { if let entry { delete(entry) } }
                .transition(.move(edge: .top).combined(with: .opacity))
                .foodRow(top: Space.s1, bottom: Space.s1)
        }
    }

    private func spoken(_ row: FoodMealRow) -> String {
        row.kcal.map { "\(FoodText.number($0)) Kilokalorien" } ?? "keine Kalorienangabe"
    }

    // MARK: Aktionen

    /// Erfassen-Feld und Coach-Pille erscheinen gemeinsam, nur beim Runterscrollen.
    private func setBars(_ visible: Bool) {
        guard visible != barsVisible else { return }
        withAnimation(reduceMotion ? nil : FormaMotion.appear) { barsVisible = visible }
        app.coachPillVisible = visible
    }

    private func addWater() {
        let entry = FoodWaterEntry(milliliters: FoodSettings.glassMl)
        changeWater { context.insert(entry) }
        waterTaps += 1
    }

    private func removeWater() {
        guard let last = water.last else { return }
        changeWater { context.delete(last) }
    }

    private func changeWater(_ block: () -> Void) {
        do {
            try FoodEntry.saveChange(in: context, block)
            // Widget und Kontrollzentrum zeigen denselben Tagesstand.
            WaterWidgetSync.sync(in: context, enabled: !app.isDemo)
        } catch {
            saveError = true
        }
    }

    private func confirm(_ item: FoodPlanItem) {
        do { try FoodPlanStore.log([item], in: context) } catch { saveError = true }
    }

    /// Standard bei Yazio und MyFitnessPal: die gleiche Mahlzeit von gestern noch einmal eintragen.
    /// Aktionen einer Mahlzeit: im „…“-Menü des Kopfes und weiterhin per Langdruck.
    @ViewBuilder private func mealActions(_ meal: FoodMeal) -> some View {
        Button { copyMeal(meal) } label: { Label("Von gestern übernehmen", systemImage: "doc.on.doc") }
        Button { templateMeal = meal } label: { Label("Vorlage einfügen", systemImage: "square.stack") }
        if entries.contains(where: { $0.meal == meal }) {
            Button { templateName = ""; savingTemplate = meal } label: {
                Label("Als Vorlage sichern", systemImage: "square.and.arrow.down")
            }
        }
    }

    /// Gab es je einen Eintrag oder Plan? Nur ein Datensatz wird gelesen.
    private func refreshOnboarding() {
        var meal = FetchDescriptor<FoodEntry>()
        meal.fetchLimit = 1
        var plan = FetchDescriptor<FoodPlanItem>()
        plan.fetchLimit = 1
        hasAnyMeal = ((try? context.fetch(meal))?.isEmpty ?? true) == false
        hasAnyPlan = ((try? context.fetch(plan))?.isEmpty ?? true) == false
    }

    private func copyMeal(_ meal: FoodMeal) {
        let from = day.adding(days: -1)
        let end = day
        let raw = meal.rawValue
        let descriptor = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.date >= from && $0.date < end && $0.mealRaw == raw },
                                                    sortBy: [SortDescriptor(\.date)])
        do {
            let previous = try context.fetch(descriptor)
            guard !previous.isEmpty else { nothingToCopy = meal.title; return }
            try FoodEntry.saveChange(in: context) {
                for entry in previous { context.insert(FoodEntry(repeating: entry, at: FoodLogDate.timestamp(day: day))) }
            }
        } catch {
            saveError = true
        }
    }

    private func saveTemplate(_ meal: FoodMeal) {
        let source = entries.filter { $0.meal == meal }
        let name = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let item = FoodTemplate.item(name: name.isEmpty ? meal.title : name, entries: source) else { return }
        do { try FoodEntry.saveChange(in: context) { context.insert(item) } } catch { saveError = true }
    }

    private func repeatEntry(_ entry: FoodEntry, in meal: FoodMeal?) {
        do {
            try FoodEntry.saveChange(in: context) {
                let copy = FoodEntry(repeating: entry, at: FoodLogDate.timestamp(day: day))
                if let meal { copy.mealRaw = meal.rawValue }
                context.insert(copy)
            }
        } catch {
            saveError = true
        }
    }

    private func remove(_ item: FoodPlanItem) {
        do {
            try FoodEntry.saveChange(in: context) { context.delete(item) }
        } catch {
            saveError = true
        }
    }

    private func delete(_ entry: FoodEntry) {
        do {
            let photo = entry.photoFile
            try FoodEntry.saveChange(in: context) { context.delete(entry) }
            FoodPhotoStore.delete(photo)
        } catch {
            deleteError = true
        }
    }
}

private extension View {
    /// Zeile ohne Fläche, Linie und Standardabstand: der Inhalt bestimmt alles.
    func foodRow(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        self
            .listRowInsets(EdgeInsets(top: top, leading: Space.page, bottom: bottom, trailing: Space.page))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// Summen mit Lücken: ohne Einträge „0“, ganz unbekannt „–“, teilweise bekannt „≥ n“.
enum FoodAmountText {
    static func text(_ values: [Double?]) -> String {
        guard !values.isEmpty else { return "0" }
        let known = values.compactMap { $0 }.filter(\.isFinite)
        guard !known.isEmpty else { return "–" }
        return (isPartial(values) ? "≥ " : "") + FoodText.number(known.reduce(0, +))
    }

    /// Mindestens ein Eintrag hat keinen (gültigen) Wert.
    static func isPartial(_ values: [Double?]) -> Bool {
        !values.isEmpty && !values.allSatisfy { $0?.isFinite == true }
    }
}
