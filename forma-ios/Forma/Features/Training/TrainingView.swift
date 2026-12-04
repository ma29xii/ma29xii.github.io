import SwiftUI
import SwiftData

enum TrainingTile: String, TileKind {
    case activities, next, routines, cardio, strength, weeklySets, history, library
    var id: String { rawValue }
    var title: String {
        switch self {
        case .next: "Als Nächstes"
        case .activities: "Aktivitäten"
        case .cardio: "Cardio"
        case .strength: "Krafttraining"
        case .weeklySets: "Muskelgruppen"
        case .routines: "Routinen"
        case .history: "Verlauf"
        case .library: "Bibliothek"
        }
    }
    var systemImage: String {
        switch self {
        case .next: "play.circle"
        case .activities: "figure.walk"
        case .cardio: "heart"
        case .strength: "dumbbell"
        case .weeklySets: "figure.strengthtraining.traditional"
        case .routines: "list.bullet.rectangle"
        case .history: "clock.arrow.circlepath"
        case .library: "books.vertical"
        }
    }
    var summary: String {
        switch self {
        case .next: "Nächste Routine mit Start-Knopf"
        case .activities: "Erfasste Aktivitäten"
        case .cardio: "Dauer, Energie und VO₂max"
        case .strength: "Arbeitssätze und Volumen"
        case .weeklySets: "Muskelkarte nach Belastung und Erholung"
        case .routines: "Deine Pläne"
        case .history: "Letzte Trainings"
        case .library: "Übungen und freies Training"
        }
    }
}

enum TrainingRoute: Hashable {
    case routine(PersistentIdentifier)
    case library
    case history
    case activities(cardioOnly: Bool)
    case activity(UUID)
    case metric(MetricKind)
}

struct TrainingStrainTarget {
    enum Tone: Equatable { case neutral, green, orange }

    let range: ClosedRange<Int>
    let status: String
    let tone: Tone
    let offersLightRoutine: Bool

    init?(strain: Int?, recovery: Int?) {
        guard let recovery, let target = RingDetailView.strainTarget(strain: strain, recovery: recovery) else { return nil }
        range = target.range
        status = target.status
        tone = switch target.status {
        case "Im Ziel": .green
        case "Über dem Ziel": .orange
        default: .neutral
        }
        offersLightRoutine = recovery < 34
    }
}

/// Einstieg für Tab und Plus-Menü-Blatt: beides zeigt dieselbe Oberfläche, `TrainingTab`.
struct TrainingHomeView: View {
    var body: some View { TrainingTab() }
}

struct SessionRow: View {
    let session: WorkoutSession
    @Environment(AppState.self) private var app
    var body: some View {
        MetricRow(title: session.title,
                  subtitle: "\(session.start.formatted(Date.FormatStyle(locale: .german).weekday(.abbreviated).day().month(.abbreviated))) · \(Format.duration(session.duration)) · \(session.workSets.count) Sätze",
                  value: Format.weight(session.volume, unit: app.weightUnit), unit: app.weightUnit.rawValue)
    }
}

struct HistoryView: View {
    @Environment(AppState.self) private var app
    @Query(sort: \WorkoutSession.start, order: .reverse) private var sessions: [WorkoutSession]
    @State private var selectedDay: Date?

    var body: some View {
        let shown = selectedDay.map { day in sessions.filter { Calendar.forma.isDate($0.start, inSameDayAs: day) } } ?? sessions
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Plate {
                    TrainingCalendarCard(dates: sessions.map(\.start), selectedDay: $selectedDay)
                        .padding(Space.s4)
                }
                .padding(.top, Space.s3)
                FormaSection(title: selectedDay.map { $0.formatted(Date.FormatStyle(locale: .german).weekday(.wide).day().month(.wide)) } ?? "Alle Trainings") {
                    if shown.isEmpty {
                        Text(selectedDay == nil ? "Noch kein Training" : "Kein Training an diesem Tag")
                            .font(.formaBody).foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    }
                    Plate {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, session in
                            if index > 0 { RowDivider() }
                            Button { app.finishedSession = session } label: { SessionRow(session: session) }.buttonStyle(.plain)
                        }
                    }
                }
                Color.clear.frame(height: Space.s7)
            }
            .padding(.horizontal, Space.page)
        }
        .formaScreen()
        .navigationTitle("Verlauf")
        .navigationBarTitleDisplayMode(.inline)
    }
}
