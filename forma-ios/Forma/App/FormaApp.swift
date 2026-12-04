import SwiftUI
import SwiftData
import BackgroundTasks

@main
struct FormaApp: App {
    nonisolated static let isUITest = ProcessInfo.processInfo.arguments.contains("-uitest")
    private static let models: [any PersistentModel.Type] = [
        Exercise.self, Routine.self, RoutineItem.self, WorkoutSession.self, SetRecord.self, JournalAnswer.self,
        FoodEntry.self, FoodLibraryItem.self, FoodWaterEntry.self, FoodFast.self, FoodWeightEntry.self,
        FoodPlanItem.self, MoodEntry.self, CaffeineEntry.self, CoachChat.self, CoachChatMessage.self
    ]
    @State private var hub = DataHub()
    @State private var app = AppState()

    init() {
        // Coach-Schlüssel aus dem App-Paket einmalig in den Schlüsselbund übernehmen.
        if !Self.isUITest {
            BundledKeys.installIfNeeded()
            // Siri-Kurzbefehle mit den aktuellen Parametern bei iOS anmelden.
            HealthShortcuts.updateAppShortcutParameters()
            BreathNudge.register()
            let backgroundHub = hub
            BackgroundRefresh.processingWork = { await backgroundHub.backgroundProcessing() }
            BackgroundRefresh.registerProcessing()
        }
    }

    var body: some Scene {
        let backgroundHub = hub
        WindowGroup {
            Group {
                if hub.isSample {
                    SampleRootView()
                        .modelContainer(for: Self.models, inMemory: true)
                } else {
                    RootView().environment(app)
                }
            }
            .environment(hub)
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
            // Apple-Health-Werte per Kurzbefehl: nur über die Aktion „Health-Daten übernehmen“, kein URL-Schema.
            .onReceive(NotificationCenter.default.publisher(for: .formaHealthImported)) { _ in
                Task { @MainActor in hub.reloadBridge() }
            }
        }
        // JournalAnswer bleibt im Schema, damit vorhandene Trainingsspeicher beim Update geöffnet werden.
        .modelContainer(for: Self.models, inMemory: FormaApp.isUITest)
        // iOS weckt Health im Hintergrund. Den nächsten Termin zuerst planen, damit er auch steht,
        // wenn iOS den Abruf vorzeitig beendet.
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.schedule()
            let result = await backgroundHub.backgroundRefresh()
            await BackgroundRefresh.record(result)
            await BackgroundRefresh.schedule()
        }
    }
}

private struct SampleRootView: View {
    @State private var app = AppState(isDemo: true)

    var body: some View {
        RootView().environment(app)
    }
}

struct RootView: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("forma.onboarded") private var onboarded = false
    /// Nur die letzten 30 Tage: mehr braucht die Wurzel nicht (Tagesbilder der Health-Quelle).
    @Query private var sessions: [WorkoutSession]
    @State private var showOnboarding = false
    @State private var plusOpen = false
    @Namespace private var coachTransition
    /// Was die Wurzel gerade präsentiert. Es folgt `app.liveWorkout` und `app.finishedSession`, solange die
    /// Trainingsseite aus dem Plus-Menü nicht offen ist (`trainingHomeOpen`); dann präsentiert sie selbst.
    @State private var shownWorkout: LiveWorkout?
    @State private var shownSummary: WorkoutSession?

    init() {
        let since = Date.now.startOfDay.adding(days: -30)
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.start >= since },
                          sort: \WorkoutSession.start, order: .reverse)
    }

    var body: some View {
        @Bindable var app = app
        // Alle vier Seiten bleiben am Leben (Scrollstand, Navigation), sichtbar ist nur die gewählte, mit sanfter Überblendung.
        // Es gibt keine System-Tab-Leiste und kein Wischen der Seiten: Gewechselt wird über `FormaDock` (auch per Wischen darüber).
        // Der Dock-Inset kommt per `safeAreaInset` normal in jeder Seite an; Seiten brauchen keinen eigenen Rand dafür.
        ZStack {
            page(.today) { TodayView() }
            page(.food) { FoodHomeView() }
            page(.training) { TrainingTab() }
            page(.health) { HealthView() }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: app.selectedTab)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FormaDock(selected: app.selectedTab, coachVisible: app.coachPillVisible, plusOpen: $plusOpen,
                      namespace: coachTransition,
                      onSelect: { app.selectTab($0) }, onOpen: { app.showCoach = true },
                      onAction: { perform($0) })
        }
        // Das „+“-Menü liegt hier, außerhalb des Insets: volle Fläche für den Schleier, Platz für das Feld.
        .overlay {
            DockPlusLayer(isOpen: plusOpen, pillVisible: app.coachPillVisible, close: closePlus,
                          onAction: { action in
                              PlusUsage.record(action)
                              closePlus()
                              perform(action)
                          },
                          onReview: { span in
                              closePlus()
                              app.requestedReview = span
                              app.showCoach = true
                          })
        }
        .quickActions()
        .onChange(of: app.selectedTab) { app.coachPillVisible = true }
        // Tipp auf die Einkaufs-Erinnerung: zum Food-Tab, der die Liste dann öffnet.
        .onChange(of: FoodShoppingRoute.shared.requested, initial: true) { _, new in
            if new { app.selectTab(.food) }
        }
        .formaHaptic(.action, trigger: app.showCoach)
        .fullScreenCover(isPresented: $app.showCoach) {
            CoachView().navigationTransition(.zoom(sourceID: CoachAskPill.sourceID, in: coachTransition))
        }
        .fullScreenCover(item: $shownWorkout) { workout in
            LiveWorkoutView(workout: workout)
        }
        // Wischt jemand die Zusammenfassung weg, gilt sie als geschlossen.
        .sheet(item: $shownSummary, onDismiss: {
            if !app.trainingHomeOpen { app.finishedSession = nil }
        }) { session in
            WorkoutSummaryView(session: session)
        }
        .sheet(isPresented: $app.showProfile) {
            ProfileView()
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView()
        }
        .overlay {
            if !app.launchReady && !FormaApp.isUITest {
                HealthStartupView().transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: app.launchReady)
        .task {
            await Task.yield()
            TrainingSeed.seedIfNeeded(context)
            if app.isDemo {
                SampleData.seedWorkouts(hub.longDays, in: context)
            }
            app.profilePhoto = ProfilePhotoStore.load()
            WaterWidgetSync.sync(in: context, enabled: !app.isDemo)
            // Training, das iOS im Hintergrund beendet hat, wiederherstellen.
            if !app.isDemo, !FormaApp.isUITest, app.liveWorkout == nil,
               let restored = LiveWorkout.restore(alreadySaved: { id in
                   ((try? context.fetchCount(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.draftID == id }))) ?? 0) > 0
               }) {
                app.liveWorkout = restored
            } else if !app.isDemo, !FormaApp.isUITest, app.liveWorkout == nil {
                // Kein Entwurf zum Wiederherstellen: übrig gebliebene Sperrbildschirm-Anzeigen beenden.
                LiveTrainingActivity.endOrphans()
            }
            if !onboarded && !FormaApp.isUITest { showOnboarding = true }
            app.launchReady = !showOnboarding
            await hub.refreshOnOpen()
        }
        .onChange(of: showOnboarding) { _, shown in
            if !shown { app.launchReady = true }
        }
        .onChange(of: app.liveWorkout?.draftID, initial: true) { _, _ in syncPresentations() }
        .onChange(of: app.finishedSession?.id, initial: true) { _, _ in syncPresentations() }
        .onChange(of: app.trainingHomeOpen) { _, _ in syncPresentations() }
        .onChange(of: sessions.count, initial: true) { _, _ in
            guard !app.isDemo else { return }
            let since = Date.now.startOfDay.adding(days: -30)
            hub.setFormaWorkouts(sessions.filter { $0.start >= since }.map {
                WorkoutSummary(name: $0.title, start: $0.start, duration: max(0, $0.duration), energy: nil, isStrength: true)
            })
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, !hub.isSample, !FormaApp.isUITest else { return }
            let plan = UserDefaults.standard.double(forKey: FoodSettings.fastHoursKey)
            try? FastingWidgetSync.sync(in: context, planHours: plan)
            FastingActivity.reconcile(in: context)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && !app.isDemo { BackgroundRefresh.schedule() }
            if phase == .active {
                WaterWidgetSync.sync(in: context, enabled: !app.isDemo)
                Task { await hub.refreshOnOpen() }
            }
        }
        // Ganz am Ende: Der Tracker liegt so auch in den hier gezeigten Sheets (Profil, Zusammenfassung) im Environment.
        .achievementTracking(healthScope: hub.achievementHealthScope)
    }
    /// Eine Seite der App. Die nicht gewählten bleiben im Baum, sind aber unsichtbar, nicht berührbar und für VoiceOver verborgen.
    private func page<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let active = app.selectedTab == tab
        return content()
            .scrollEdgeEffectStyle(.soft, for: .all)
            .opacity(active ? 1 : 0)
            .allowsHitTesting(active)
            .accessibilityHidden(!active)
            .zIndex(active ? 1 : 0)
    }

    private func closePlus() {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.15)) { plusOpen = false }
    }

    private func perform(_ action: QuickAction) {
        // Fitness ist ein Tab; die Aktion springt dorthin statt ein Blatt zu öffnen.
        if action == .training { app.selectTab(.training) } else { app.requestedAction = action }
    }

    private func syncPresentations() {
        let blocked = app.trainingHomeOpen
        shownWorkout = blocked ? nil : app.liveWorkout
        shownSummary = blocked ? nil : app.finishedSession
    }
}

/// Planung des Hintergrundabrufs. Wann genau, entscheidet iOS.
@MainActor
enum BackgroundRefresh {
    static let identifier = "com.ma29xii.forma.refresh"
    /// Nächtlicher Lauf mit mehr Zeit: Verlauf nachladen, Lücken füllen, Apple Health abgleichen.
    static let processingIdentifier = "com.ma29xii.forma.process"
    static let failuresKey = "forma.refresh.failures"
    /// Wird in `FormaApp.body` gesetzt; der Nachtlauf ruft es auf.
    static var processingWork: (@MainActor @Sendable () async -> Void)?
    /// Ergebnis der letzten Terminanfrage für das Profil: frühester Zeitpunkt (Sekunden), Fehlertext, Zeitpunkt der Anfrage.
    static let plannedKey = "forma.refresh.planned"
    static let errorKey = "forma.refresh.error"
    static let attemptKey = "forma.refresh.attempt"

    static func schedule() {
        guard !FormaApp.isUITest else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        let now = Date.now
        let defaults = UserDefaults.standard
        guard let start = earliestStart(after: now, calendar: .autoupdatingCurrent,
                                        lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                        failures: defaults.integer(forKey: failuresKey)) else { return }
        request.earliestBeginDate = start
        defaults.set(Date.now.timeIntervalSince1970, forKey: attemptKey)
        scheduleProcessing()
        do {
            try BGTaskScheduler.shared.submit(request)
            defaults.set(start.timeIntervalSince1970, forKey: plannedKey)
            defaults.removeObject(forKey: errorKey)
        } catch {
            defaults.removeObject(forKey: plannedKey)
            defaults.set(message(for: error), forKey: errorKey)
        }
    }

    /// Morgens (5 bis 11 Uhr, nach dem Aufwachen) frühestens in 30 Minuten, sonst in höchstens 3 Stunden
    /// oder zum nächsten Morgen um 5:30. iOS entscheidet nach Nutzung, wann es wirklich weckt; der frühe Termin gibt mehr Chancen.
    /// `failures`: Fehlversuche in Folge (verdoppelt die Wartezeit ab 15 Minuten, höchstens 6 Stunden).
    /// `lowPower`: Energiesparmodus, dann frühestens in 4 Stunden.
    nonisolated static func earliestStart(after now: Date, calendar: Calendar, lowPower: Bool = false,
                                          failures: Int = 0) -> Date? {
        let hour = calendar.component(.hour, from: now)
        var start: Date
        if (5..<11).contains(hour) {
            start = now.addingTimeInterval(30 * 60)
        } else {
            guard let morning = calendar.nextDate(after: now, matching: DateComponents(hour: 5, minute: 30),
                                                  matchingPolicy: .nextTime) else { return nil }
            // Nachts (23 bis 5 Uhr) gibt es nichts Neues zu holen: erst zum Morgen.
            start = hour >= 23 || hour < 5 ? morning : min(morning, now.addingTimeInterval(3 * 3600))
        }
        if failures > 0 {
            let wait = min(15 * 60 * pow(2, Double(min(failures, 6) - 1)), 6 * 3600)
            start = max(start, now.addingTimeInterval(wait))
        }
        if lowPower { start = max(start, now.addingTimeInterval(4 * 3600)) }
        return start
    }

    /// Nach einem Lauf: Fehlversuche zählen (Abruf unvollständig oder nicht gespeichert), sonst zurücksetzen.
    static func record(_ result: DataHub.RefreshResult) {
        let defaults = UserDefaults.standard
        switch result {
        case .partial, .storageFailed: defaults.set(defaults.integer(forKey: failuresKey) + 1, forKey: failuresKey)
        case .updated, .unchanged: defaults.removeObject(forKey: failuresKey)
        case .superseded, .sample: break
        }
    }

    /// Meldet den Nachtlauf an (frühestens 2:30, nur mit Netz). iOS startet ihn nur, wenn das Gerät sonst ruht.
    static func scheduleProcessing() {
        guard !FormaApp.isUITest else { return }
        let request = BGProcessingTaskRequest(identifier: processingIdentifier)
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        request.earliestBeginDate = Calendar.autoupdatingCurrent.nextDate(
            after: .now, matching: DateComponents(hour: 2, minute: 30), matchingPolicy: .nextTime)
        try? BGTaskScheduler.shared.submit(request)
    }

    private final class TaskBox: @unchecked Sendable {
        let task: BGTask
        init(_ task: BGTask) { self.task = task }
    }

    /// Muss beim Start laufen, bevor die App fertig geladen ist.
    static func registerProcessing() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: processingIdentifier, using: nil) { @Sendable task in
            let box = TaskBox(task)
            let work = Task { @MainActor in
                scheduleProcessing()
                await processingWork?()
                box.task.setTaskCompleted(success: !Task.isCancelled)
            }
            box.task.expirationHandler = { work.cancel() }
        }
    }

    private static func message(for error: any Error) -> String {
        switch (error as? BGTaskScheduler.Error)?.code {
        case .notPermitted: "Hintergrundaktualisierung ist für Health aus (iOS-Einstellungen)."
        case .unavailable: "Auf diesem Gerät nicht verfügbar."
        case .tooManyPendingTaskRequests: "iOS hat schon zu viele Termine vorgemerkt."
        default: "iOS hat den Termin abgelehnt."
        }
    }
}
