import SwiftUI
import SwiftData

/// Wurzel des Training-Tabs, aufgebaut wie die Startseite von Hevy:
/// Schnellstart, Routinen nach Ordnern, letzte Trainings, Bibliothek, Plan, Hevy.
/// Live-Training und Zusammenfassung präsentiert weiter die App-Wurzel über `app.liveWorkout` / `app.finishedSession`.
struct TrainingTab: View {
    private enum Route: Hashable {
        case routine(PersistentIdentifier), library, history, plan, hevy, plates
    }

    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @Environment(DataHub.self) private var hub
    @Environment(\.dismiss) private var dismiss
    /// Als Blatt (Plus-Menü) präsentiert die Wurzel nicht über dem Blatt: dann zeigt die Seite Live-Training und Zusammenfassung selbst.
    @Environment(\.isPresented) private var isPresented
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var path: [Route] = []
    @State private var routineToDelete: Routine?
    @State private var plan = TrainingPlan.load()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if app.isDemo { SampleDataBadge() }
                    quickStart
                    planCard
                    routineSections
                    recent
                    muscles
                    tools
                    Color.clear.frame(height: Space.s7)
                }
                .padding(.horizontal, Space.page)
            }
            .refreshable { await hub.refresh() }
            .formaScreen()
            .navigationTitle("Training")
            .navigationBarTitleDisplayMode(.large)
            .onAppear { plan = TrainingPlan.load(); migratePlan() }
            .toolbar {
                if isPresented {
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { app.showProfile = true } label: { Image(systemName: "person.crop.circle") }
                            .accessibilityLabel("Profil und Einstellungen")
                    }
                }
            }
            .fullScreenCover(item: isPresented ? Bindable(app).liveWorkout : .constant(nil)) { LiveWorkoutView(workout: $0) }
            .sheet(item: isPresented ? Bindable(app).finishedSession : .constant(nil)) { WorkoutSummaryView(session: $0) }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .routine(let id):
                    if let r = context.model(for: id) as? Routine { RoutineEditorView(routine: r) }
                case .library: ExerciseLibraryView()
                case .history: HistoryView()
                case .plan: TrainingPlanView()
                case .hevy: HevyConnectView()
                case .plates: PlateCalculatorView()
                }
            }
            .confirmationDialog("„\(routineToDelete?.name ?? "")“ löschen?",
                                isPresented: Binding(get: { routineToDelete != nil }, set: { if !$0 { routineToDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    if let r = routineToDelete { context.delete(r); try? context.save() }
                    routineToDelete = nil
                }
            }
        }
    }

    // MARK: Abschnitte

    private var quickStart: some View {
        FormaSection(title: "Schnellstart") {
            Button("Leeres Training starten") { app.liveWorkout = LiveWorkout.empty() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("training.empty")
        }
    }

    @ViewBuilder private var planCard: some View {
        if let next = plan.next(from: .now, existing: Set(routines.map(TrainingPlan.token))),
           let routine = routines.first(where: { TrainingPlan.token($0) == next.name }) {
            FormaSection(title: next.offset == 0 ? "Heute geplant" : "Als Nächstes") {
                Plate {
                    Button { start(routine) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(routine.name).font(.formaHeadline)
                                Text(next.offset == 0 ? "\(routine.items.count) Übungen · \(routine.totalSets) Sätze"
                                     : TrainingPlan.weekdayNames[(TrainingPlan.weekday(of: .now) - 1 + next.offset) % 7])
                                    .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "play.fill")
                        }
                        .padding(Space.s4)
                        .frame(minHeight: 56)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(routine.name) starten")
                }
            }
        }
    }

    @ViewBuilder private var routineSections: some View {
        FormaSection(title: "Routinen") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s3) { newRoutineButton; libraryButton }
                VStack(spacing: Space.s2) { newRoutineButton; libraryButton }
            }
            if routines.isEmpty {
                Text("Noch keine Routine").font(.formaBody).foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
        ForEach(Array(Routine.grouped(routines).enumerated()), id: \.offset) { _, group in
            FormaSection(title: group.folder ?? "Meine Routinen") {
                VStack(spacing: Space.s3) {
                    ForEach(group.routines) { routineCard($0) }
                }
            }
        }
    }

    private var newRoutineButton: some View {
        Button { newRoutine() } label: {
            Label("Neue Routine", systemImage: "plus").font(.formaBody).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
    }

    private var libraryButton: some View {
        Button { path.append(.library) } label: {
            Label("Bibliothek", systemImage: "books.vertical").font(.formaBody).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
    }

    private func routineCard(_ routine: Routine) -> some View {
        Plate {
            VStack(alignment: .leading, spacing: Space.s2) {
                HStack {
                    Text(routine.name).font(.formaHeadline)
                    Spacer()
                    Menu {
                        Button("Bearbeiten", systemImage: "pencil") { path.append(.routine(routine.persistentModelID)) }
                        Button("Duplizieren", systemImage: "plus.square.on.square") {
                            routine.duplicate(in: context, existingNames: routines.map(\.name)); try? context.save()
                        }
                        Button("Löschen", systemImage: "trash", role: .destructive) { routineToDelete = routine }
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Mehr zu \(routine.name)")
                }
                Text(routine.sortedItems.prefix(4).map(\.exerciseName).joined(separator: ", "))
                    .font(.formaCaption).foregroundStyle(Theme.textSecondary).lineLimit(2)
                Button("Routine starten") { start(routine) }
                    .buttonStyle(PrimaryButtonStyle(height: 44))
                    .accessibilityIdentifier(routine.persistentModelID == routines.first?.persistentModelID ? "training.start" : "training.routine.start")
            }
            .padding(Space.s4)
        }
    }

    @ViewBuilder private var recent: some View {
        if !sessions.isEmpty {
            FormaSection(title: "Letzte Trainings") {
                Plate {
                    ForEach(Array(sessions.prefix(3).enumerated()), id: \.element.id) { i, s in
                        if i > 0 { RowDivider() }
                        Button { app.finishedSession = s } label: { SessionRow(session: s) }.buttonStyle(.plain)
                    }
                }
                Button("Alle Trainings") { path.append(.history) }
                    .font(.formaBody).frame(minHeight: 44)
            }
        }
    }

    /// Muskelkarte der letzten 7 Tage: Arbeitssätze je Hauptmuskel, auf den höchsten Wert normiert.
    @ViewBuilder private var muscles: some View {
        let cutoff = Calendar.forma.date(byAdding: .day, value: -7, to: .now) ?? .now
        let counts = sessions.filter { $0.start >= cutoff }.flatMap(\.workSets).reduce(into: [Muscle: Double]()) { acc, set in
            for m in ExerciseCatalog.muscles(for: set.exerciseName, group: nil).primary { acc[m, default: 0] += 1 }
        }
        if let top = counts.values.max(), top > 0 {
            FormaSection(title: "Muskeln · 7 Tage") {
                Plate {
                    MuscleMapView(intensity: counts.mapValues { $0 / top }, showsBoth: true)
                        .frame(height: 180)
                        .padding(Space.s4)
                        .accessibilityHidden(true)
                }
                .accessibilityIdentifier("fitness.muscles")
            }
        }
    }

    private var tools: some View {
        FormaSection(title: "Mehr") {
            Plate {
                toolRow("Trainingsplan", "calendar") { path.append(.plan) }
                RowDivider()
                toolRow("Scheibenrechner", "circle.grid.2x1") { path.append(.plates) }
                RowDivider()
                toolRow("Hevy", "arrow.triangle.2.circlepath") { path.append(.hevy) }
            }
        }
    }

    private func toolRow(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.formaBody)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).padding(.horizontal, Space.s4)
        }
        .buttonStyle(.plain)
    }

    // MARK: Aktionen

    /// Alte Pläne speicherten Routinennamen; jetzt steht dort eine feste Kennung.
    private func migratePlan() {
        var migrated = plan
        migrated.migrateLegacyNames(Dictionary(routines.map { ($0.name, TrainingPlan.token($0)) }, uniquingKeysWith: { a, _ in a }))
        if migrated != plan { plan = migrated; plan.save() }
    }

    private func start(_ routine: Routine) {
        routine.lastUsed = .now
        try? context.save()
        app.liveWorkout = LiveWorkout.from(routine, history: sessions, adjustment: app.workoutAdjustment)
    }

    private func newRoutine() {
        let names = routines.map(\.name)
        var name = "Neue Routine"
        var n = 2
        while names.contains(name) { name = "Neue Routine \(n)"; n += 1 }
        let r = Routine(name: name)
        context.insert(r)
        try? context.save()
        path.append(.routine(r.persistentModelID))
    }
}
