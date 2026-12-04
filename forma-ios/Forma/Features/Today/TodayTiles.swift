import SwiftData
import SwiftUI

struct StepsDetail: View {
    @Environment(DataHub.self) private var hub
    let snapshot: DashboardDay
    let hours: [HourlyMetrics]

    var body: some View {
        let points = hours.compactMap { hour in
            hour.steps.map { HealthChartPoint(date: hour.start, value: $0) }
        }
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s3) {
                if hub.isSample { SampleDataBadge() }
                DashboardCard {
                    VStack(alignment: .leading, spacing: Space.s2) {
                        DashboardHeading(title: Format.dayTitle(snapshot.day.date))
                        Text(snapshot.day.steps.map { Format.number($0) } ?? "Keine Messung")
                            .font(.formaBigNumber)
                            .formaNumberTransition(snapshot.day.steps ?? 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardPadding()
                }
                StepsDaytimeCard(hours: hours, now: .now)
                HourlyValueChart(title: "Schritte pro Stunde", points: points, color: Theme.strain,
                                 maximum: max(100, (points.map(\.value).max() ?? 0) * 1.1),
                                 valueText: { Format.number($0) })
                DailyHistoryChart(title: "Schritte pro Tag",
                                  points: (snapshot.history + [snapshot.day]).compactMap { day in
                    day.steps.map { HealthChartPoint(date: day.date, value: $0) }
                }, color: Theme.strain, valueText: { Format.number($0) }, anchor: snapshot.day.date)
            }
            .padding(.horizontal, Space.page)
            .padding(.vertical, Space.s4)
        }
        .dashboardScreen()
        .navigationTitle("Schritte")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Karten unter dem Today-Kopf. Kopf und Kennzahlen (mit Schritten) bleiben immer sichtbar.
enum TodayTile: String, TileKind {
    case bodyWeather, coach, readiness, bodySignals, healthMonitor, stress, energy, weekly, metrics, sleepPlan, hydration
    case sleepDebt, calmTime, streak
    case morningBriefing, mission, autoWorkout, experiment, weekPlan
    case periodReview, energyCurve, morningDial
    case illness, alcoholEffect, recoveryIndex

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bodyWeather: "Körper-Wetter"
        case .energyCurve: "Energie-Kurve"
        case .morningDial: "Morgen-Regler"
        case .illness: "Krankheitsfrühwarnung"
        case .alcoholEffect: "Nach Alkohol"
        case .recoveryIndex: "Erholung · 4 Wochen"
        case .coach: "Coach"
        case .readiness: "Bereit für"
        case .bodySignals: "Körpersignale"
        case .sleepDebt: "Schlafschuld"
        case .calmTime: "Erholte Zeit"
        case .streak: "Serie"
        case .healthMonitor: "Health Monitor"
        case .stress: "Stress Monitor"
        case .energy: "Energie"
        case .weekly: "Wochenrückblick"
        case .periodReview: "Rückblick Woche und Monat"
        case .morningBriefing: "Morgen-Briefing"
        case .mission: "Wochen-Mission"
        case .autoWorkout: "Training erkannt"
        case .experiment: "Gewohnheit"
        case .weekPlan: "Wochenplan"
        case .metrics: "Schritte"
        case .sleepPlan: "Schlafplan"
        case .hydration: "Wasser"
        }
    }
    var systemImage: String {
        switch self {
        case .bodyWeather: "cloud.sun"
        case .energyCurve: "bolt.horizontal"
        case .morningDial: "moon.stars"
        case .illness: "cross.case"
        case .alcoholEffect: "wineglass"
        case .recoveryIndex: "arrow.counterclockwise.heart"
        case .coach: "sparkle"
        case .readiness: "figure.run"
        case .bodySignals: "thermometer.medium"
        case .sleepDebt: "bed.double"
        case .calmTime: "leaf"
        case .streak: "flame"
        case .healthMonitor: "heart.text.square"
        case .stress: "gauge.with.dots.needle.33percent"
        case .energy: "bolt.fill"
        case .weekly: "calendar"
        case .periodReview: "chart.bar.doc.horizontal"
        case .morningBriefing: "sunrise.fill"
        case .mission: "target"
        case .autoWorkout: "figure.mixed.cardio"
        case .experiment: "flask"
        case .weekPlan: "calendar.badge.clock"
        case .metrics: "figure.walk"
        case .sleepPlan: "moon.stars"
        case .hydration: "drop.fill"
        }
    }
    var summary: String { title }
    /// Standard sind sechs Kacheln (Health Monitor, Stress, Energie, Schritte, Schlafplan, Wasser) plus Coach-Zeile,
    /// Wochen-Mission und Wochenrückblick, der sich selbst ausblendet. Der Rest steht über „Anpassen“ bereit.
    /// Körpersignale und Schlafschuld sind an und blenden sich ohne Daten selbst aus.
    static var defaultHidden: Set<Self> { [.morningBriefing, .calmTime, .streak] }
    static var requiredVisible: Set<Self> { [.metrics] }
    static func storedKinds(for id: String) -> [Self] { Self(rawValue: id).map { [$0] } ?? [] }

    /// Speicherschlüssel der Anordnung. v3 gilt seit den sechs Standardkacheln.
    static let storageKey = "forma.tiles.today.v3"
    static let legacyStorageKey = "forma.tiles.today.v2"

    /// Übernimmt eine selbst angepasste v2-Anordnung einmalig nach v3. Wer nie angepasst hat, bekommt den neuen Standard.
    static func migrateStorage(in defaults: UserDefaults = .standard) {
        if defaults.object(forKey: storageKey) == nil,
           let legacy = defaults.string(forKey: legacyStorageKey), !legacy.isEmpty {
            defaults.set(legacy, forKey: storageKey)
        }
        showSignalTilesOnce(in: defaults)
    }

    /// Einmalig: Körpersignale und Schlafschuld waren bisher ausgeblendet gespeichert. Jetzt sind sie Standard,
    /// also erscheinen sie auch bei bestehender Anordnung (danach gilt wieder die Wahl der Person).
    static let signalTilesMigrationKey = "forma.tiles.today.signalsOn.v1"
    static func showSignalTilesOnce(in defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: signalTilesMigrationKey) else { return }
        defaults.set(true, forKey: signalTilesMigrationKey)
        guard let stored = defaults.string(forKey: storageKey), !stored.isEmpty else { return }
        var arrangement = TileArrangement<Self>(storage: stored)
        arrangement.hidden.subtract([.bodySignals, .sleepDebt])
        defaults.set(arrangement.storage, forKey: storageKey)
    }
}

struct TodayWaterCard: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @Query private var entries: [FoodWaterEntry]
    @AppStorage(FoodSettings.waterGoalKey) private var goal = FoodSettings.defaultWaterMl
    @State private var saveError = false

    init(day: Date) {
        let start = day.startOfDay
        let end = start.adding(days: 1)
        _entries = Query(filter: #Predicate<FoodWaterEntry> { $0.date >= start && $0.date < end })
    }

    var body: some View {
        let total = entries.reduce(0) { $0 + $1.milliliters }
        let target = FoodSettings.waterRange.contains(goal) ? goal : FoodSettings.defaultWaterMl
        let value = "\(Format.number(total)) von \(Format.number(target)) ml"
        let filled = TileVariantRules.filledDrops(total: Double(total), goal: Double(target))
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                NavigationLink {
                    FoodWaterView()
                } label: {
                    VStack(alignment: .leading, spacing: Space.s3) {
                        Label("Wasser", systemImage: "drop.fill")
                            .font(.formaCaptionStrong)
                            .foregroundStyle(Theme.strain)
                        Text(value).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                        HStack(spacing: Space.s1) {
                            ForEach(0..<8, id: \.self) { index in
                                Image(systemName: "drop.fill")
                                    .font(.title3)
                                    .foregroundStyle(index < filled ? Theme.strain : Theme.track)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Wasser")
                .accessibilityValue(value)
                .accessibilityIdentifier("today.hydration")
                HStack(spacing: Space.s2) {
                    ForEach([250, 500], id: \.self) { ml in
                        Button { add(Double(ml)) } label: {
                            Label("\(ml) ml", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .tint(Theme.strain)
                        .accessibilityLabel("\(ml) Milliliter trinken")
                        .accessibilityIdentifier("today.hydration.add.\(ml)")
                    }
                }
            }
            .cardPadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .alert("Konnte nicht gespeichert werden", isPresented: $saveError) { Button("OK", role: .cancel) {} }
    }

    private func add(_ milliliters: Double) {
        do {
            try FoodEntry.saveChange(in: context) { context.insert(FoodWaterEntry(milliliters: milliliters)) }
            WaterWidgetSync.sync(in: context, enabled: !app.isDemo)
        } catch {
            saveError = true
        }
    }
}

/// Laufendes Gewohnheits-Experiment; ohne eines nimmt die Kachel keinen Platz ein.
struct TodayExperimentCard: View {
    @Environment(DataHub.self) private var hub

    var body: some View {
        if ExperimentStore.load(isSample: hub.isSample).current != nil { ExperimentSegmentsTile() }
    }
}
