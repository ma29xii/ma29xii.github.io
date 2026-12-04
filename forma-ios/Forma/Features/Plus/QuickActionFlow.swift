import SwiftUI
import SwiftData

/// Öffnet die gewählte Schnellaktion als Blatt und nimmt Aufträge von Siri, Kurzbefehlen und Steuerelementen an.
private struct QuickActionFlow: ViewModifier {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var destination: QuickAction?
    /// Seit wann ein Scan-Auftrag auf das Ende des Trainings wartet; nach 15 Minuten ist er veraltet.
    @State private var scanHeldSince: Date?

    private var nextRoutine: Routine? {
        PlusLogic.nextRoutineIndex(lastUsed: routines.map(\.lastUsed)).map { routines[$0] }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: app.requestedAction) { _, action in
                guard let action else { return }
                app.requestedAction = nil
                choose(action)
            }
            // Kurzbefehle und Steuerelemente: erst nach dem Start, nie über ein anderes offenes Fenster.
            .onChange(of: HealthIntentRouter.shared.pending) { _, _ in routeIntent() }
            .onChange(of: app.launchReady) { _, _ in routeIntent() }
            .onChange(of: app.showProfile) { _, _ in routeIntent() }
            .onChange(of: app.finishedSession?.id) { _, _ in routeIntent() }
            .onChange(of: app.isWorkoutSummaryActive) { _, _ in routeIntent() }
            .onChange(of: app.liveWorkout?.draftID) { _, _ in routeIntent() }
            .onChange(of: destination) { _, new in
                if new == .training { app.trainingHomeOpen = true }
                routeIntent()
            }
            // Erst nach dem Schließen darf die Wurzel ein laufendes Training wieder zeigen.
            .sheet(item: $destination, onDismiss: { app.trainingHomeOpen = false }) { action in
                switch action {
                case .track: PlusFood.track()
                case .scan: PlusFood.scan()
                case .plan: PlusFood.plan()
                case .training: PlusFood.training()
                case .water: PlusFood.water()
                case .fasting: PlusFood.fasting()
                case .weight: PlusFood.weight()
                case .mood: PlusMoodSheet()
                case .caffeine: PlusCaffeineSheet()
                case .breathe: BreathingSession()
                case .sleepPlan: PlusSleepPlanSheet()
                case .morning: MorgenReglerSheet()
                case .quickTraining: EmptyView()
                }
            }
    }

    private func choose(_ action: QuickAction) {
        switch action {
        case .quickTraining: startTraining()
        default: destination = action
        }
    }

    /// Übernimmt eine wartende Anfrage von Siri, Kurzbefehl oder Steuerelement.
    private func routeIntent() {
        // Erst ansehen, dann verbrauchen: Was jetzt nicht gezeigt werden kann, bleibt in der Warteschlange
        // und läuft weiter, sobald das Hindernis weg ist (Profil zu, Training beendet, Sheet geschlossen).
        guard app.launchReady, !app.showProfile, !trainingEndBlocksWindows, destination == nil,
              let request = HealthIntentRouter.shared.pending else { return }
        // Ein laufendes Training liegt als Vollbild darüber; der Scanner wartet, bis es beendet ist.
        if request == .scanFood, app.liveWorkout != nil {
            if scanHeldSince == nil { scanHeldSince = .now }
            return
        }
        let held = scanHeldSince
        scanHeldSince = nil
        guard HealthIntentRouter.shared.consume() != nil else { return }
        if request == .scanFood, let held, Date.now.timeIntervalSince(held) > 15 * 60 { return }
        switch request {
        case .startTraining: startTraining(freeIfNoRoutine: true)
        case .scanFood: destination = .scan
        case .logMeal: destination = .track
        case .logCaffeine: destination = .caffeine
        case .logWeight: destination = .weight
        case .breathe: destination = .breathe
        }
    }

    /// Zwischen „Training beenden“ und geschlossener Zusammenfassung (inklusive der 450 ms davor)
    /// darf kein weiteres Fenster aufgehen.
    private var trainingEndBlocksWindows: Bool {
        app.isWorkoutSummaryActive
    }

    private func startTraining(freeIfNoRoutine: Bool = false) {
        // Läuft schon ein Training, liegt es als Vollbild da. Nichts doppelt starten.
        guard app.liveWorkout == nil else { return }
        guard let routine = nextRoutine else {
            if freeIfNoRoutine { app.liveWorkout = LiveWorkout.empty() }
            return
        }
        routine.lastUsed = .now
        try? context.save()
        app.liveWorkout = LiveWorkout.from(routine, history: sessions, adjustment: app.workoutAdjustment)
    }
}

extension View {
    /// Hängt die Schnellaktionen samt Zielen an die Wurzel der App.
    func quickActions() -> some View { modifier(QuickActionFlow()) }
}
