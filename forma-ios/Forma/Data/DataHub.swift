import Foundation
import SwiftUI

/// Vereint den Google-Import, den gesicherten Stand und die lokalen Krafttrainings.
@MainActor
@Observable
final class DataHub {
    private let googleService: any GoogleHealthImporting
    private let defaults: UserDefaults
    private let cacheURL: URL?
    private let now: () -> Date
    private let calendar: () -> Calendar
    private let notify: (@MainActor (DataHub, CivilDay?, Int) async -> String?)?
    private let manageSystemState: Bool
    private let isUITest: Bool
    let achievementTracker: AchievementTracker
    private var accountID: String?
    private var connectionFailure: String?
    private var connecting = false
    private var loginInFlight = false
    private var revocationAttempt: UUID?
    private static let pendingDeletionKey = "forma.google.pendingLocalDeletion"
    private static let pendingDisconnectKey = "forma.google.pendingCredentialDeletion"
    private static let revocationKey = "forma.google.revocationStatus"

    var google: GoogleConnection {
        guard googleService.isConfigured else { return .notConfigured }
        if connecting { return .connecting }
        if let connectionFailure {
            return .failed([connectionFailure, localCopyNote, revocationStatus?.notice].compactMap { $0 }.joined(separator: " "))
        }
        return accountID == nil ? .disconnected : .connected(lastSync: lastUpdate)
    }

    private var storedDays: [DayMetrics] = []
    private var archivedDays: [CivilDay: DayMetrics] = [:]
    private var displayTimeZone: TimeZone?
    /// Apple-Health-Werte als zweite Quelle. Sie füllen nur, was Google für einen Tag nicht liefert.
    private(set) var healthKitDays: [DayMetrics] = []
    @ObservationIgnored private let healthKit = HealthKitSource()
    /// Apple-Health-Werte, die ein Kurzbefehl übergeben hat (Weg ohne HealthKit-Entitlement). Echte HealthKit-Werte
    /// gehen vor; die Übergabe füllt, was HealthKit nicht liefert.
    private(set) var bridge: HealthImportStore.Stored
    @ObservationIgnored private let bridgeStore: HealthImportStore
    private var appleDays: [DayMetrics] { HealthKitOverlay.fill(healthKitDays, with: bridge.days) }
    var longDays: [DayMetrics] {
        HealthKitOverlay.fill(googleDays, with: isSample ? [] : appleDays, appleFirst: appleFirst)
    }

    /// Nimmt Kurzbefehl-Zeilen an (Einrichtungsseite, Zwischenablage, `forma://`-Adresse).
    @discardableResult
    func importHealth(_ text: String) -> HealthImportStore.Outcome {
        let outcome = bridgeStore.importText(text, calendar: calendar(), now: now())
        if outcome.saved {
            bridge = outcome.stored
            publishWidgets()
            freezeFinishedDays()
        }
        return outcome
    }

    /// Der Kurzbefehl läuft in einem eigenen Prozess oder im Hintergrund; beim Öffnen den Bestand neu lesen.
    func reloadBridge() {
        let loaded = bridgeStore.load()
        guard loaded != bridge else { return }
        bridge = loaded
        publishWidgets()
    }


    /// Apple Health wird nur gelesen, wenn du es in den Einstellungen verbunden hast.
    private(set) var appleHealthEnabled = UserDefaults.standard.bool(forKey: DataHub.appleEnabledKey)
    private(set) var healthKitLastSync: Date?
    /// Gruppen, in denen Apple Health Vorrang vor Google Health hat.
    private(set) var appleFirst = SourcePriority.load()
    private static let appleEnabledKey = "forma.applehealth.enabled"

    enum AppleHealthStatus: Equatable {
        case unavailable, disconnected, connected(lastSync: Date?), problem(String)
    }

    var appleHealth: AppleHealthStatus {
        guard HealthKitAccess.isEntitled else { return .unavailable }
        if let issue = healthKitIssue { return .problem(issue) }
        return appleHealthEnabled ? .connected(lastSync: healthKitLastSync) : .disconnected
    }

    func setApple(first: Bool, for group: MetricGroup) {
        if first { appleFirst.insert(group) } else { appleFirst.remove(group) }
        SourcePriority.save(appleFirst)
        publishWidgets()
    }

    /// Trennt nur Apple Health in Forma (iOS-Freigabe bleibt, sie lässt sich nur in iOS-Einstellungen entziehen).
    func disconnectAppleHealth() {
        appleHealthEnabled = false
        UserDefaults.standard.set(false, forKey: Self.appleEnabledKey)
        healthKitDays = []
        nativeWeights = []
        healthKitLastSync = nil
        healthKitIssue = nil
        publishWidgets()
    }

    /// Gewichtsreihe aus Apple Health (21 Tage), älteste zuerst. Leer, solange HealthKit nicht freigegeben ist.
    private(set) var nativeWeights: [WeightPoint] = []
    /// Gewichte aus Apple Health: HealthKit, ergänzt um die Werte des Kurzbefehls (HealthKit gewinnt je Tag).
    var healthKitWeights: [WeightPoint] {
        let calendar = calendar()
        var byDay = Dictionary(bridge.weights.map { (calendar.startOfDay(for: $0.date), WeightPoint(date: $0.date, kg: $0.kg)) },
                               uniquingKeysWith: { _, last in last })
        for point in nativeWeights { byDay[calendar.startOfDay(for: point.date)] = point }
        let cutoff = calendar.startOfDay(for: now()).adding(days: -21)
        return byDay.values.filter { $0.date >= cutoff }.sorted { $0.date < $1.date }
    }

    /// Eingefrorene Scores abgeschlossener Tage für die Rückschau in Today.
    private(set) var daySnapshots: [String: DaySnapshot]
    /// Fehler bei Tagesbildern und Apple Health; erscheint nur in Einstellungen → Datenquellen.
    private(set) var snapshotIssue: String?

    func snapshot(on day: Date) -> DaySnapshot? {
        daySnapshots[DaySnapshotStore.key(day, calendar: calendar())]
    }

    /// Tagesansicht für Today und die Detailseiten. Heute rechnet live; ein Vortag nimmt seine Werte aus dem Verlauf
    /// und die eingefrorenen Scores aus `snapshot(on:)`.
    func dashboardDay(on date: Date, today: Date) -> DashboardDay {
        if date >= today {
            let recent = days
            return DashboardDay(day: recent.last { $0.date == today } ?? DayMetrics(date: today), history: recent)
        }
        let all = imageDays
        let day = HubDayImages(days: all, calendar: calendar()).metrics(on: date) ?? DayMetrics(date: date)
        return DashboardDay(day: day, history: all, frozen: snapshot(on: date))
    }

    private func freezeFinishedDays() {
        guard !isSample, !isUITest else { return }
        let calendar = calendar()
        let frozen = DaySnapshotStore.freezing(daySnapshots, days: longDays, today: calendar.startOfDay(for: now()).adding(days: -1),
                                               calendar: calendar)
        guard frozen != daySnapshots else { return }
        guard DaySnapshotStore.standard.save(frozen) else {
            snapshotIssue = "Die Tagesbilder konnten nicht gespeichert werden."
            return
        }
        snapshotIssue = nil
        daySnapshots = frozen
    }

    /// Auf Tipp in den Einstellungen: fragt die Freigabe an (falls nötig) und lädt Apple-Health-Werte.
    func connectAppleHealth() async {
        guard !isSample, !isUITest, HealthKitAccess.isEntitled else { return }
        guard await healthKit.authorize() else {
            healthKitIssue = "Apple Health hat die Freigabe nicht erteilt. Erlaube sie in iOS unter Einstellungen → Health → Datenzugriff."
            return
        }
        appleHealthEnabled = true
        UserDefaults.standard.set(true, forKey: Self.appleEnabledKey)
        await refreshHealthKit()
    }

    func refreshHealthKit() async {
        guard !isSample, !isUITest, appleHealthEnabled else { return }
        let loaded = await healthKit.load(days: 60, calendar: calendar(), now: now())
        nativeWeights = await healthKit.weights(days: 21, now: now())
        healthKitIssue = healthKit.issue
        if healthKit.issue == nil { healthKitLastSync = now() }
        guard loaded != healthKitDays else { return }
        healthKitDays = loaded
        publishWidgets()
    }
    private(set) var healthKitIssue: String?

    private var googleDays: [DayMetrics] {
        let calendar = calendar()
        if isSample {
            let today = calendar.startOfDay(for: now())
            if storedDays.last?.date == today, displayTimeZone == calendar.timeZone { return storedDays }
            return SampleData.days(endingAt: today, calendar: calendar)
        }
        guard !storedDays.isEmpty, displayTimeZone != calendar.timeZone else { return storedDays }
        return SyncStore.normalized(storedDays, today: calendar.startOfDay(for: now()), calendar: calendar)
    }
    private(set) var hasLoaded = false
    private(set) var activeSource: DataSourceKind = .google
    private(set) var isLoading = false
    private(set) var lastUpdate: Date?
    private(set) var lastBackgroundSync: Date?
    private(set) var lastBackgroundAttempt: Date?
    private var syncWarning: String?
    private var localCopyNote: String?
    private var widgetCopyNote: String?
    @ObservationIgnored private var widgetDeletionPending = false
    private(set) var revocationStatus: GoogleRevocation?
    private(set) var lastBackgroundIssue: String?
    /// „Schlaf 7 · Schritte 120 …“ vom letzten Abruf der aktuellen Tage; leer, solange nichts abgerufen wurde.
    private(set) var importCounts: String?
    private(set) var notificationIssue: String?
    var syncNote: String? {
        let notes = [localCopyNote, widgetCopyNote, revocationStatus?.notice, syncWarning, notificationIssue, lastBackgroundIssue,
                     snapshotIssue]
            .compactMap { $0 }
        return notes.isEmpty ? nil : notes.joined(separator: " ")
    }
    private(set) var formaWorkouts: [WorkoutSummary] = []
    private var rawFormaWorkouts: [WorkoutSummary] = []
    private(set) var profileRevision = 0
    private var storedHours: [Date: HourlyMetrics] = [:]
    private var historyThrough: CivilDay?
    private var historyGaps: Set<CivilDay> = []
    private(set) var generation = 0
    private(set) var seriesFreshness: [MetricSeries: SeriesFreshness] = [:]
    private var latestRecentCheck: Date?
    var lastGoogleCheck: Date? { latestRecentCheck }
    var hasGoogleMeasurementsForToday: Bool {
        guard !isSample else { return false }
        let today = CivilDay(now(), in: calendar())
        return seriesFreshness.values.contains { $0.latestMeasurementDay == today }
            || hours.contains { $0.heartRate != nil }
    }
    private var recentFailed: Set<MetricSeries> = []
    private var recentPulseFailed = false
    private var connectionGeneration = 0
    private var inFlight: Task<RefreshResult, Never>?
    private var attemptID: UUID?
    private var waiters: Set<UUID> = []
    private var historyTask: Task<Void, Never>?
    /// Wie weit der Verlauf in dieser Sitzung zurück geladen ist, und ob die Rückwärtssuche bis 2007 fertig ist.
    private(set) var historyReach: Date?
    private(set) var historyDone = false
    /// „Verlauf bis März 2019 geladen“ bzw. „… wird geladen“; `nil`, solange nichts lief.
    var historyProgress: String? {
        guard let historyReach else { return nil }
        let month = historyReach.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "de_DE")))
        return historyDone ? "Verlauf komplett bis \(month)." : "Verlauf bis \(month) geladen, lädt weiter …"
    }
    @ObservationIgnored private var sampleRollover: Task<Void, Never>?

    var preferredSource: DataSourceKind {
        didSet {
            guard oldValue != preferredSource else { return }
            if !isUITest { defaults.set(preferredSource.rawValue, forKey: "forma.source") }
            invalidateRefresh()
            showPreferredSource(invalidateWidgetTimeline: true)
            if !loginInFlight { Task { await syncAndNotify(background: false) } }
        }
    }

    convenience init() {
        self.init(googleService: GoogleHealthService(), defaults: .standard, cacheURL: SyncStore.fileURL,
                  isUITest: ProcessInfo.processInfo.arguments.contains("-uitest"), manageSystemState: true,
                  notify: CoachNotifier.afterSync)
    }

    init(googleService: any GoogleHealthImporting, defaults: UserDefaults, cacheURL: URL?,
         now: @escaping () -> Date = { .now }, calendar: @escaping () -> Calendar = { .forma },
         isUITest: Bool = false, manageSystemState: Bool = false,
         notify: (@MainActor (DataHub, CivilDay?, Int) async -> String?)? = nil) {
        self.googleService = googleService
        self.defaults = defaults
        self.cacheURL = cacheURL
        self.now = now
        self.calendar = calendar
        self.isUITest = isUITest
        self.manageSystemState = manageSystemState
        self.notify = notify
        // Nur die echte App liest und schreibt den Kurzbefehl-Bestand; Tests bleiben ohne Datei.
        let store: HealthImportStore = manageSystemState ? .standard : HealthImportStore(url: nil)
        bridgeStore = store
        bridge = store.load()
        daySnapshots = [:]
        if !isUITest {
            let loaded = DaySnapshotStore.standard.load()
            daySnapshots = loaded.snapshots
            snapshotIssue = loaded.issue
        }
        achievementTracker = AchievementTracker(defaults: defaults)
        preferredSource = isUITest ? .sample : Self.source(from: defaults.string(forKey: "forma.source"))
        if !isUITest {
            defaults.set(preferredSource.rawValue, forKey: "forma.source")
            if manageSystemState {
                CoachProviders.monitorConsent()
                defaults.removeObject(forKey: "forma.healthAuthorized")
                _ = Keychain.set(nil, for: "fitbit.tokens")
            }
            switch defaults.string(forKey: Self.revocationKey) {
            case "inProgress", "unconfirmed": revocationStatus = .unconfirmed
            default: break
            }
            if defaults.bool(forKey: Self.pendingDisconnectKey) { retryCredentialDeletion() }
            if defaults.bool(forKey: Self.pendingDeletionKey) { _ = deleteCache() }
            if !defaults.bool(forKey: Self.pendingDisconnectKey) { accountID = googleService.accountID }
            lastBackgroundSync = defaults.object(forKey: "forma.google.lastBackgroundSync") as? Date
            lastBackgroundAttempt = defaults.object(forKey: "forma.google.lastBackgroundAttempt") as? Date
            lastBackgroundIssue = defaults.string(forKey: "forma.google.lastBackgroundIssue")
            importCounts = defaults.string(forKey: "forma.google.lastCounts")
        }
        showPreferredSource()
        if manageSystemState, !isUITest, isSample || accountID == nil {
            CoachNotifier.removeCoachNotifications(now: now())
        }
    }

    nonisolated static func source(from stored: String?) -> DataSourceKind {
        stored == DataSourceKind.sample.rawValue ? .sample : .google
    }

    private func showPreferredSource(invalidateWidgetTimeline: Bool = false) {
        defer { publishWidgets(invalidateTimeline: invalidateWidgetTimeline) }
        sampleRollover?.cancel()
        sampleRollover = nil
        activeSource = preferredSource
        syncWarning = nil
        resetSnapshot()
        if isSample {
            storedDays = []
            refreshSampleData()
            hasLoaded = true
        } else if !defaults.bool(forKey: Self.pendingDeletionKey),
                  let accountID, let cached = SyncStore.load(from: cacheURL),
                  cached.source == DataSourceKind.google.rawValue, cached.accountID == accountID {
            let calendar = calendar()
            var legacyCalendar = calendar
            if let zone = cached.dayTimeZone.flatMap(TimeZone.init(identifier:)) { legacyCalendar.timeZone = zone }
            storedDays = SyncStore.normalized(cached.days.map { $0.sanitized() }, today: calendar.startOfDay(for: now()),
                                              calendar: calendar, legacyCalendar: legacyCalendar)
            let first = storedDays.first?.date ?? .distantPast
            for day in cached.days where SyncStore.hasData(day) {
                if let projected = day.sanitized().onCivilDay(in: calendar, legacyCalendar: legacyCalendar),
                   projected.date < first, let key = projected.civilDay {
                    archivedDays[key] = projected
                }
            }
            displayTimeZone = calendar.timeZone
            storedHours = Dictionary((cached.hours ?? []).map { ($0.start, $0) }, uniquingKeysWith: { _, newer in newer })
            historyThrough = cached.historyThroughDay ?? cached.historyThrough.map { CivilDay($0, in: legacyCalendar) }
            historyGaps = Set(cached.historyGapDays ?? (cached.historyGaps ?? []).map { CivilDay($0, in: legacyCalendar) })
            seriesFreshness = cached.series ?? [:]
            lastUpdate = cached.series == nil ? nil : cached.updated
            latestRecentCheck = seriesFreshness.values.map(\.checkedAt).max() ?? cached.updated
            recentFailed = cached.recentFailed ?? []
            recentPulseFailed = cached.recentPulseFailed ?? false
            // F5-12: Eine gespeicherte Teilstörung ist beim Start veraltet; der nächste Abruf meldet sie neu.
            if cached.dayTimeZone == nil || cached.days.contains(where: { $0.civilDay == nil }) {
                var migrated = cached
                migrated.days = archivedDays.values.sorted { $0.date < $1.date } + storedDays
                migrated.updated = lastUpdate
                migrated.historyThroughDay = historyThrough
                migrated.historyGapDays = historyGaps.sorted()
                migrated.dayTimeZone = calendar.timeZone.identifier
                if !SyncStore.save(migrated, to: cacheURL) {
                    syncWarning = "Die lokale Kopie konnte nicht aktualisiert werden. Health versucht es beim nächsten Abruf erneut."
                }
            }
            hasLoaded = true
        } else {
            hasLoaded = false
        }
    }

    func connectGoogle() async {
        guard !loginInFlight, accountID == nil, googleService.isConfigured, !isUITest else { return }
        if defaults.bool(forKey: Self.pendingDisconnectKey) { retryCredentialDeletion() }
        guard !defaults.bool(forKey: Self.pendingDisconnectKey), deleteCache() else { return }
        let generation = connectionGeneration
        loginInFlight = true
        connecting = true
        connectionFailure = nil
        do {
            defer {
                loginInFlight = false
                if connectionGeneration == generation { connecting = false }
            }
            try await googleService.connect()
            guard connectionGeneration == generation else { return }
            accountID = googleService.accountID
            invalidateRefresh()
            revocationAttempt = nil
            setRevocationStatus(nil)
            localCopyNote = nil
            if preferredSource != .google {
                preferredSource = .google
            }
        } catch GoogleHealthError.cancelled {
            // Ein geschlossener Anmeldedialog lässt sich erneut öffnen.
        } catch GoogleHealthError.loginRevocationUnconfirmed(let reason) {
            setRevocationStatus(.unconfirmed)
            if connectionGeneration == generation { connectionFailure = reason }
        } catch is CancellationError {
        } catch {
            guard connectionGeneration == generation else { return }
            connectionFailure = Self.message(for: error)
        }
        guard connectionGeneration == generation, accountID != nil else { return }
        await refresh()
    }

    func disconnectGoogle() {
        guard !isUITest else { return }
        let disconnectedAccount = accountID
        connectionGeneration += 1
        connecting = false
        accountID = nil
        connectionFailure = nil
        defaults.set(true, forKey: Self.pendingDisconnectKey)
        clearGoogleCopy(for: disconnectedAccount)
        retryCredentialDeletion()
    }

    private func retryCredentialDeletion() {
        do {
            let revocation = try googleService.disconnect()
            defaults.removeObject(forKey: Self.pendingDisconnectKey)
            connectionFailure = nil
            guard let revocation else { return }
            setRevocationStatus(.inProgress)
            let attempt = UUID()
            revocationAttempt = attempt
            Task {
                let status = await revocation.value
                guard revocationAttempt == attempt else { return }
                setRevocationStatus(status)
                revocationAttempt = nil
            }
        } catch {
            connectionFailure = Self.message(for: error)
        }
    }

    private func setRevocationStatus(_ status: GoogleRevocation?) {
        revocationStatus = status
        switch status {
        case .inProgress: defaults.set("inProgress", forKey: Self.revocationKey)
        case .unconfirmed: defaults.set("unconfirmed", forKey: Self.revocationKey)
        case .confirmed, nil: defaults.removeObject(forKey: Self.revocationKey)
        }
    }

    func deleteLocalHealthCopy() {
        guard !isUITest else { return }
        clearGoogleCopy(for: accountID)
    }

    private func clearGoogleCopy(for account: String?) {
        invalidateRefresh()
        if let account { achievementTracker.deleteHealth(scope: AchievementHealthScope(accountID: account)) }
        resetSnapshot()
        publishWidgets(invalidateTimeline: true)
        _ = deleteCache()
        syncWarning = nil
        notificationIssue = nil
        recordBackgroundIssue(nil)
        lastBackgroundSync = nil
        lastBackgroundAttempt = nil
        defaults.removeObject(forKey: "forma.google.lastBackgroundSync")
        defaults.removeObject(forKey: "forma.google.lastBackgroundAttempt")
        defaults.removeObject(forKey: "forma.google.lastCounts")
        importCounts = nil
    }

    @discardableResult
    private func deleteCache() -> Bool {
        defaults.set(true, forKey: Self.pendingDeletionKey)
        do {
            try SyncStore.clear(at: cacheURL)
            defaults.removeObject(forKey: Self.pendingDeletionKey)
            localCopyNote = "Die lokale Gesundheitskopie ist gelöscht."
            return true
        } catch {
            localCopyNote = "Die lokale Gesundheitskopie konnte nicht gelöscht werden. Versuche es im Profil erneut."
            return false
        }
    }

    private func resetSnapshot() {
        lastUpdate = nil
        latestRecentCheck = nil
        seriesFreshness = [:]
        recentFailed = []
        recentPulseFailed = false
        historyThrough = nil
        historyGaps = []
        historyReach = nil
        historyDone = false
        storedHours = [:]
        archivedDays = [:]
        if !isSample { storedDays = [] }
    }

    private func invalidateRefresh() {
        generation += 1
        inFlight?.cancel()
        inFlight = nil
        historyTask?.cancel()
        historyTask = nil
        attemptID = nil
        waiters = []
        isLoading = false
        if manageSystemState && !isUITest {
            CoachProviders.invalidateConversation()
            CoachNotifier.removeCoachNotifications(now: now())
        }
    }

    var isSample: Bool { activeSource == .sample }

    /// Auch von der flüchtigen Trainingsvorschau als Aktualisierungsschlüssel verwendbar.
    var sampleDay: Date? {
        isSample ? calendar().startOfDay(for: now()) : nil
    }

    private func refreshSampleData() {
        guard isSample else { return }
        let calendar = calendar()
        let current = now()
        let today = calendar.startOfDay(for: current)
        if storedDays.last?.date != today || calendar.timeZone != displayTimeZone {
            storedDays = SampleData.days(endingAt: today, calendar: calendar)
            displayTimeZone = calendar.timeZone
        }
        sampleRollover?.cancel()
        guard manageSystemState, let tomorrow = calendar.startOfDay(offsetBy: 1, from: today) else { return }
        sampleRollover = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(max(0.1, tomorrow.timeIntervalSince(current)))) }
            catch { return }
            guard !Task.isCancelled else { return }
            self?.refreshSampleData()
        }
    }

    /// Erfolge gelten je Google-Konto; mit Beispieldaten werden keine gesammelt.
    var achievementHealthScope: AchievementHealthScope? {
        guard !isSample, !storedDays.isEmpty, let accountID else { return nil }
        return AchievementHealthScope(accountID: accountID)
    }
    var today: DayMetrics { days.last ?? DayMetrics(date: calendar().startOfDay(for: now())) }
    var yesterday: DayMetrics? { days.count > 1 ? days[days.count - 2] : nil }
    var history: [DayMetrics] { Array(days.dropLast()) }

    var stepGoalToday: Int? {
        let recent = days
        guard let day = recent.last else { return nil }
        let snapshot = DashboardDay(day: day, history: Array(recent.dropLast()))
        return StepGoal.target(on: day.date, history: snapshot.history, recovery: snapshot.recovery,
                               sleepScore: snapshot.sleepScore, sleepDebt: snapshot.sleepDebt,
                               strainTarget: snapshot.recovery.map { ScoreEngine.target(recovery: $0) }, calendar: calendar())
    }

    var days: [DayMetrics] {
        let recent = Array(longDays.suffix(30))
        let calendar = calendar()
        let today = calendar.startOfDay(for: now())
        if !isSample, let last = recent.last, last.date != today {
            return includingFormaWorkouts(SyncStore.normalized(recent, today: today, keepDays: 30, calendar: calendar))
        }
        if !isSample, recent.isEmpty, !formaWorkouts.isEmpty {
            return includingFormaWorkouts(SyncStore.normalized([], today: today, keepDays: 30, calendar: calendar))
        }
        return includingFormaWorkouts(recent)
    }

    /// Alle bekannten Tage für den Tageswähler: Archiv (ältere Tage) plus die gespeicherten letzten Monate.
    var imageDays: [DayMetrics] {
        let recent = longDays
        let older = archivedDays.values.filter { day in recent.first.map { day.date < $0.date } ?? true }
        return includingFormaWorkouts(older.sorted { $0.date < $1.date } + recent)
    }

    func dashboardHistory(recent: [DayMetrics]) -> [DayMetrics] {
        guard let first = recent.first else { return [] }
        return includingFormaWorkouts(longDays.filter { $0.date < first.date }) + recent
    }

    /// Von Hand eingetragene Nickerchen (`NapStore`); als gespeicherte Eigenschaft, damit Ansichten neu rechnen.
    private(set) var manualNaps: [String: TimeInterval] = NapStore.load()

    func setNap(_ seconds: TimeInterval?, on day: Date) {
        guard !isSample else { return }
        manualNaps = NapStore.set(seconds, on: day)
    }

    private func includingFormaWorkouts(_ source: [DayMetrics]) -> [DayMetrics] {
        var days = source
        if !isSample, !manualNaps.isEmpty {
            let calendar = calendar()
            for i in days.indices {
                guard let manual = manualNaps[NapStore.stamp(days[i].date, calendar: calendar)] else { continue }
                days[i].napSeconds = max(days[i].napSeconds ?? 0, manual)
            }
        }
        guard !isSample, !formaWorkouts.isEmpty else { return days }
        let calendar = calendar()
        let workoutsByDay = Dictionary(grouping: formaWorkouts) { calendar.startOfDay(for: $0.start) }
        var result = days
        for i in result.indices {
            for workout in workoutsByDay[result[i].date] ?? [] {
                if !result[i].workouts.contains(where: { workout.isDuplicate(of: $0) }) {
                    result[i].workouts.append(workout)
                }
            }
        }
        return result
    }

    func setFormaWorkouts(_ workouts: [WorkoutSummary]) {
        rawFormaWorkouts = workouts
        applyFormaWorkouts()
    }

    /// Ein bestätigter Auto-Workout-Vorschlag (G13) zählt wie ein eigenes Training.
    func confirmAutoWorkout(_ candidate: AutoWorkoutDetector.Candidate) {
        AutoWorkoutStore.confirm(candidate)
        applyFormaWorkouts()
    }

    private func applyFormaWorkouts() {
        let merged = rawFormaWorkouts + AutoWorkoutStore.confirmed()
        guard merged != formaWorkouts else { return }
        formaWorkouts = merged
        publishWidgets()
    }

    /// Widgets bekommen Daten, sobald es welche gibt: Google-Konto, Apple Health oder der gespeicherte Verlauf.
    private var hasWidgetData: Bool {
        !isSample && (accountID != nil || !healthKitDays.isEmpty || !bridge.days.isEmpty || !storedDays.isEmpty)
    }

    private func publishWidgets(invalidateTimeline: Bool = false) {
        guard manageSystemState, !isUITest else { return }
        let calendar = calendar()
        let currentTime = now()
        let today = CivilDay(currentTime, in: calendar)
        // Bei Teilabrufen kann ein Teil des sichtbaren Stands älter sein.
        let checkedAt = seriesFreshness.values
            .filter { $0.latestMeasurementDay == today && calendar.isDate($0.checkedAt, inSameDayAs: currentTime) }
            .map(\.checkedAt).min()
        var snapshot: WidgetSnapshot?
        if hasWidgetData {
            let recent = days
            if let day = recent.last {
                let dashboard = DashboardDay(day: day, history: dashboardHistory(recent: recent))
                snapshot = WidgetBridge.snapshot(for: dashboard, checkedAt: checkedAt ?? currentTime, calendar: calendar)
            }
            // Bei einem verspäteten Morgenabruf bleibt der letzte Messstand beschriftet sichtbar.
            if !invalidateTimeline, latestRecentCheck != nil {
                snapshot = snapshot ?? WidgetSnapshotStore.shared.read()
            }
        }
        updateWidgetCopy(snapshot, invalidateTimeline: invalidateTimeline)
    }

    private func updateWidgetCopy(_ snapshot: WidgetSnapshot?, invalidateTimeline: Bool = false) {
        let saved = WidgetBridge.publish(snapshot, invalidateTimeline: invalidateTimeline)
        WidgetBridge.publishWeek(hasWidgetData ? dashboardHistory(recent: days) : [], updatedAt: now(), calendar: calendar(), invalidateTimeline: invalidateTimeline)
        let current = now()
        let sleepPlan = SleepPlanner.load(in: defaults)
        let needInfo = sleepNeed(for: sleepPlan)
        let need = needInfo.duration
        WidgetBridge.publishDay(!hasWidgetData ? nil : WidgetBridge.daySnapshot(
            days: days, person: person,
            formaSessions: formaWorkouts.map { (start: $0.start, minutes: $0.duration / 60) },
            sleepNeed: need, bedtime: sleepPlan
                .nextWindow(after: current, sleepNeed: needInfo.tonight, calendar: calendar())?.bed,
            updatedAt: current, calendar: calendar()))
        let coach = hasWidgetData ? days.last.map { TodayInsight.sentence(for: DashboardDay(day: $0, history: dashboardHistory(recent: days))) } : nil
        WidgetBridge.publishExtras(coach.map { WidgetDayExtras(day: calendar().startOfDay(for: current), coach: $0) })
        widgetDeletionPending = !saved && (snapshot == nil || widgetDeletionPending)
        // F5-12: Nur das Löschen ist für dich wichtig; ein verpasstes Update wird beim nächsten Abruf nachgeholt.
        if hasWidgetData && WidgetSnapshotStore.shared.fileURL == nil {
            widgetCopyNote = "Die App und die Widgets können auf diesem iPhone keinen gemeinsamen Speicher öffnen."
        } else {
            widgetCopyNote = saved || snapshot != nil ? nil : "Die Widget-Kopie konnte nicht gelöscht werden. Health versucht es erneut."
        }
    }

    var person: PersonInfo {
        if isSample { return SampleData.person(at: now(), calendar: calendar()) }
        _ = profileRevision
        let year = defaults.integer(forKey: "forma.birthYear")
        let sex = BiologicalSex(rawValue: defaults.string(forKey: "forma.sex") ?? "") ?? .unknown
        if (1901...Calendar.forma.component(.year, from: .now)).contains(year) {
            return PersonInfo(birthDate: nil, sex: sex, origin: .manual, birthYear: year)
        }
        return PersonInfo(birthDate: nil, sex: sex, origin: .missing)
    }

    func profileChanged() {
        profileRevision += 1
        guard manageSystemState, !isUITest else { return }
        let current = generation
        Task {
            let issue = await CoachNotifier.reconcileBedtime(self, generation: current)
            if generation == current { notificationIssue = issue }
        }
    }

    func canScheduleCoach(_ generation: Int) -> Bool {
        generation == self.generation && accountID != nil && activeSource == .google && !Task.isCancelled
    }

    var bedtimeBasisIsConfirmedMissing: Bool {
        let calendar = calendar()
        guard let latestRecentCheck, calendar.isDate(latestRecentCheck, inSameDayAs: now()) else { return false }
        let strainMissing = !availability.strain && recentFailed.isDisjoint(with: [.activeEnergy, .workouts])
        let sleepHistoryMissing = !ScoreEngine.hasSleepHistory(history) && !recentFailed.contains(.sleep)
        return strainMissing || sleepHistoryMissing
    }

    func reportNotificationIssue(_ issue: String?, generation: Int) {
        if generation == self.generation { notificationIssue = issue }
    }

    var hours: [HourlyMetrics] {
        isSample ? HourlyMetrics.samples(for: today) : cachedHours(for: now())
    }

    func cachedHours(for date: Date) -> [HourlyMetrics] {
        guard !isSample else { return [] }
        let calendar = calendar()
        let day = calendar.startOfDay(for: date)
        return storedHours.values.filter { calendar.startOfDay(for: $0.start) == day }.sorted { $0.start < $1.start }
    }

    func loadHours(for date: Date) async -> [HourlyMetrics] {
        guard activeSource == .google, accountID != nil else { return [] }
        let calendar = calendar()
        let start = calendar.startOfDay(for: date)
        let end = min(calendar.startOfDay(offsetBy: 1, from: start) ?? start, now())
        let previous = cachedHours(for: date)
        if start == calendar.startOfDay(for: now()) || previous.contains(where: { $0.heartRate != nil }) { return previous }
        let current = generation
        guard let pulses = try? await googleService.loadPulse(from: start, until: end, calendar: calendar),
              current == generation, !Task.isCancelled else { return current == generation ? previous : [] }
        for pulse in pulses {
            var hour = storedHours[pulse.start] ?? pulse
            hour.heartRate = pulse.heartRate
            hour.heartRateOrigin = pulse.heartRateOrigin
            storedHours[pulse.start] = hour
        }
        return cachedHours(for: date)
    }

    var hourlyEstimates: [HourlyEstimate] {
        HourlyEstimate.timeline(hours: hours, today: today, history: history)
    }

    struct Availability: Equatable {
        var recovery: Bool
        var sleep: Bool
        var strain: Bool
    }

    var availability: Availability {
        Availability(recovery: today.hrv != nil && baseline(\.hrv) != nil
                     || today.restingHR != nil && baseline(\.restingHR) != nil,
                     sleep: today.sleep != nil, strain: today.activeEnergy != nil || !today.workouts.isEmpty)
    }

    var scores: DayScores { ScoreEngine.scores(today: today, history: history) }

    var measuredSleepNeed: TimeInterval? {
        CoachEngine.measuredSleepNeed(scores, strainAvailable: availability.strain, history: history)
    }
    /// Bedarf samt Stufe für Plan und Erinnerung; rechnet auch ohne Messdaten.
    func sleepNeed(for plan: SleepPlanner) -> SleepPlanner.Need {
        plan.need(measured: measuredSleepNeed, age: person.age(at: now()),
                  napCredit: ScoreEngine.napCredit(today.napSeconds ?? 0))
    }
    var ringScores: DayScores { scores }

    var yesterdayScores: DayScores? {
        guard let yesterday, days.count > 2 else { return nil }
        return ScoreEngine.scores(today: yesterday, history: Array(days.dropLast(2)))
    }

    func scores(for index: Int) -> DayScores {
        ScoreEngine.scores(today: days[index], history: Array(days.prefix(index)))
    }

    func hasRecoveryBasis(at index: Int) -> Bool {
        let days = self.days
        guard days.indices.contains(index) else { return false }
        let day = days[index]
        let prior = Array(days.prefix(index))
        return day.hrv != nil && ScoreEngine.baseline(for: \.hrv, today: day, history: prior) != nil
            || day.restingHR != nil && ScoreEngine.baseline(for: \.restingHR, today: day, history: prior) != nil
    }

    func baseline(_ keyPath: KeyPath<DayMetrics, Double?>) -> ScoreEngine.Baseline? {
        ScoreEngine.baseline(for: keyPath, today: today, history: history)
    }

    enum RefreshResult: Equatable {
        case updated
        case partial(Set<MetricSeries>)
        case storageFailed
        case unchanged
        case superseded
        case sample

        var isFresh: Bool {
            switch self {
            case .updated, .partial: true
            default: false
            }
        }
    }

    struct SeriesFreshness: Equatable, Codable, Sendable {
        let checkedAt: Date
        let latestMeasurementDay: CivilDay?
    }

    @discardableResult
    func backgroundRefresh() async -> RefreshResult {
        async let apple: Void = refreshHealthKit()
        let result = await syncAndNotify(background: true)
        await apple
        return result
    }

    /// Nachtlauf (BGProcessingTask): Apple Health, dann Verlauf nachladen und Lücken füllen, bis die Zeit endet.
    func backgroundProcessing() async {
        await refreshHealthKit()
        startHistoryIfNeeded(generation: generation)
        await withTaskCancellationHandler {
            await historyTask?.value
        } onCancel: {
            Task { @MainActor in self.historyTask?.cancel() }
        }
    }

    func refreshOnOpen() async {
        reloadBridge()
        // Nicht bei jedem Vordergrundwechsel 60 Tage neu lesen: höchstens alle 5 Minuten.
        if healthKitLastSync.map({ now().timeIntervalSince($0) > 300 }) ?? true {
            Task { await refreshHealthKit() }
        }
        defer { freezeFinishedDays() }
        guard let checked = latestRecentCheck, !isSample else {
            await syncAndNotify(background: false)
            return
        }
        let calendar = calendar()
        let current = now()
        let morning = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: current) ?? current
        let staleAfter: TimeInterval = ProcessInfo.processInfo.isLowPowerModeEnabled ? 2 * 3600 : 30 * 60
        if !calendar.isDate(checked, inSameDayAs: current) || (current >= morning && checked < morning)
            || current.timeIntervalSince(checked) > staleAfter {
            await syncAndNotify(background: false)
        } else {
            startHistoryIfNeeded(generation: generation)
        }
    }

    @discardableResult
    func refresh() async -> RefreshResult {
        await syncAndNotify(background: false)
    }

    @discardableResult
    func syncAndNotify(background: Bool) async -> RefreshResult {
        if widgetDeletionPending { updateWidgetCopy(nil) }
        if isSample {
            refreshSampleData()
            return .sample
        }
        guard !Task.isCancelled, googleService.isConfigured, !loginInFlight,
              !defaults.bool(forKey: Self.pendingDisconnectKey),
              !defaults.bool(forKey: Self.pendingDeletionKey) else { return .unchanged }
        let current = generation
        if background {
            lastBackgroundAttempt = now()
            defaults.set(lastBackgroundAttempt, forKey: "forma.google.lastBackgroundAttempt")
        }

        let waiter = UUID()
        let task: Task<RefreshResult, Never>
        if let inFlight, !inFlight.isCancelled {
            task = inFlight
        } else {
            // F5-12: Warnungen gelten nur für den letzten Abruf.
            syncWarning = nil
            task = startRecentRefresh(generation: current)
        }
        waiters.insert(waiter)
        let result = await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            Task { @MainActor [weak self] in self?.releaseWaiter(waiter) }
        }
        releaseWaiter(waiter)
        guard generation == current else { return .superseded }
        if Task.isCancelled {
            if background { recordBackgroundIssue("Der letzte Hintergrundabruf wurde unterbrochen.") }
            return .superseded
        }
        if background {
            switch result {
            case .updated, .partial:
                let today = CivilDay(now(), in: calendar())
                if seriesFreshness.values.contains(where: { $0.checkedAt == latestRecentCheck && $0.latestMeasurementDay == today }) {
                    lastBackgroundSync = latestRecentCheck
                    defaults.set(lastBackgroundSync, forKey: "forma.google.lastBackgroundSync")
                    recordBackgroundIssue(nil)
                } else {
                    recordBackgroundIssue("Der letzte Hintergrundabruf hat keine Messungen für heute bestätigt.")
                }
            case .storageFailed, .unchanged:
                recordBackgroundIssue("Der letzte Hintergrundabruf konnte keine aktuellen Daten sichern.")
            case .superseded:
                recordBackgroundIssue("Der letzte Hintergrundabruf wurde unterbrochen.")
            case .sample: break
            }
        } else {
            if result == .updated { recordBackgroundIssue(nil) }
            if result.isFresh || (result == .unchanged && syncWarning == nil) {
                startHistoryIfNeeded(generation: current)
            }
        }
        return result
    }

    private func recordBackgroundIssue(_ issue: String?) {
        lastBackgroundIssue = issue
        defaults.set(issue, forKey: "forma.google.lastBackgroundIssue")
    }

    private func releaseWaiter(_ id: UUID) {
        guard waiters.remove(id) != nil, waiters.isEmpty else { return }
        inFlight?.cancel()
    }

    private func startRecentRefresh(generation: Int) -> Task<RefreshResult, Never> {
        let id = UUID()
        let task = Task { @MainActor in
            defer {
                if attemptID == id {
                    attemptID = nil
                    inFlight = nil
                    waiters = []
                    isLoading = false
                    hasLoaded = true
                }
            }
            return await performRecentRefresh(generation: generation)
        }
        attemptID = id
        inFlight = task
        isLoading = true
        return task
    }

    private enum RefreshWindowChange: Error { case localDayChanged }

    private func performRecentRefresh(generation: Int, canRetryWindow: Bool = true) async -> RefreshResult {
        do {
            try googleService.restore()
            guard let account = googleService.accountID else { return .unchanged }
            if accountID != account {
                if manageSystemState {
                    CoachProviders.invalidateConversation()
                    CoachNotifier.removeCoachNotifications(now: now())
                }
                accountID = account
                showPreferredSource(invalidateWidgetTimeline: true)
            }
            let calendar = calendar()
            let today = calendar.startOfDay(for: now())
            guard let end = calendar.startOfDay(offsetBy: 1, from: today),
                  let recentLimit = calendar.startOfDay(offsetBy: -6, from: today),
                  let oldest = calendar.startOfDay(offsetBy: -179, from: today) else { return .unchanged }
            let recent = latestRecentCheck
                .flatMap { calendar.startOfDay(offsetBy: -1, from: min($0, today)) }
                .map { max(recentLimit, $0) } ?? recentLimit
            let recentDay = CivilDay(recent, in: calendar)
            let summary = try await googleService.load(from: recent, until: end, calendar: calendar, includePulse: true)
            try checkRefresh(generation, account: account, today: today, calendar: calendar)
            let through = min(historyThrough ?? recentDay, recentDay)
            var gaps = historyGaps
            if let checked = latestRecentCheck,
               var upper = calendar.startOfDay(offsetBy: 1, from: checked), upper < recent {
                upper = recent
                while upper > checked && upper > oldest {
                    gaps.insert(CivilDay(upper, in: calendar))
                    guard let previous = calendar.startOfDay(offsetBy: -14, from: upper) else { break }
                    upper = previous
                }
            }
            let result = merge(summary, account: account, today: today, calendar: calendar, from: recent, until: end,
                               through: through, gaps: gaps, updatesCurrent: true)

            if result.isFresh, let notify {
                let todayKey = CivilDay(today, in: calendar)
                let confirmedSleep = !summary.failed.contains(.sleep) && summary.days.contains {
                    ($0.civilDay ?? CivilDay($0.date, in: calendar)) == todayKey && $0.sanitized().hasMeasurement(for: .sleep)
                }
                let issue = await notify(self, confirmedSleep ? todayKey : nil, generation)
                try Task.checkCancellation()
                guard generation == self.generation else { return .superseded }
                notificationIssue = issue
            }
            return result
        } catch RefreshWindowChange.localDayChanged {
            guard canRetryWindow else { return .superseded }
            return await performRecentRefresh(generation: generation, canRetryWindow: false)
        } catch is CancellationError {
            return .superseded
        } catch {
            guard generation == self.generation, !Task.isCancelled else { return .superseded }
            handleImportError(error)
            return .unchanged
        }
    }

    private func startHistoryIfNeeded(generation: Int) {
        guard historyTask == nil, let accountID, let historyThrough else { return }
        let calendar = calendar()
        let today = calendar.startOfDay(for: now())
        guard let oldest = calendar.date(from: DateComponents(year: 2007, month: 1, day: 1)),
              historyThrough > CivilDay(oldest, in: calendar) || !historyGaps.isEmpty else { return }
        historyTask = Task {
            defer { if self.generation == generation { historyTask = nil } }
            do {
                try await fillHistory(account: accountID, generation: generation, today: today, oldest: oldest,
                                      calendar: calendar)
            } catch is CancellationError {
            } catch RefreshWindowChange.localDayChanged {
            } catch {
                if self.generation == generation { handleImportError(error) }
            }
        }
    }

    private func fillHistory(account: String, generation: Int, today: Date, oldest: Date,
                             calendar: Calendar) async throws {
        while let upper = historyThrough?.start(in: calendar), upper > oldest {
            let recentBoundary = calendar.startOfDay(offsetBy: -179, from: today) ?? today
            let count = upper > recentBoundary ? 14 : 90
            guard let start = calendar.startOfDay(offsetBy: -count, from: upper) else { return }
            let lower = max(oldest, start)
            let imported = try await googleService.load(from: lower, until: upper, calendar: calendar, includePulse: false)
            try checkRefresh(generation, account: account, today: today, calendar: calendar)
            var gaps = historyGaps
            if !imported.failed.isEmpty { gaps.insert(CivilDay(upper, in: calendar)) }
            let result = merge(imported, account: account, today: today, calendar: calendar, from: lower, until: upper,
                               through: CivilDay(lower, in: calendar), gaps: gaps, updatesCurrent: false)
            guard result.isFresh else { return }
            historyReach = lower
        }
        historyDone = true
        guard let gap = historyGaps.max(), let upper = gap.start(in: calendar), upper > oldest,
              let start = calendar.startOfDay(offsetBy: -90, from: upper) else { return }
        let lower = max(oldest, start)
        let imported = try await googleService.load(from: lower, until: upper, calendar: calendar, includePulse: false)
        try checkRefresh(generation, account: account, today: today, calendar: calendar)
        var gaps = historyGaps
        if imported.failed.isEmpty { gaps.remove(gap) }
        _ = merge(imported, account: account, today: today, calendar: calendar, from: lower, until: upper,
                  through: historyThrough, gaps: gaps, updatesCurrent: false)
    }

    private func handleImportError(_ error: any Error) {
        if let problem = error as? GoogleHealthError,
           problem == .reauthorize || problem == .incompleteConsent || problem == .notLinked {
            disconnectGoogle()
            let details = [Self.message(for: error), connectionFailure].compactMap { $0 }
            connectionFailure = details.joined(separator: " ")
        } else {
            syncWarning = Self.message(for: error)
        }
    }

    private func checkRefresh(_ generation: Int, account: String, today: Date, calendar: Calendar) throws {
        try Task.checkCancellation()
        guard generation == self.generation, account == accountID else { throw CancellationError() }
        guard today == calendar.startOfDay(for: now()), calendar.timeZone == self.calendar().timeZone else {
            throw RefreshWindowChange.localDayChanged
        }
    }

    private func merge(_ imported: GoogleHealthService.Import, account: String, today: Date, calendar: Calendar,
                       from: Date, until: Date, through: CivilDay?, gaps: Set<CivilDay>,
                       updatesCurrent: Bool) -> RefreshResult {
        var failed = imported.failed
        if failed.contains(.steps), imported.unpairedEnergy == nil { failed.insert(.activeEnergy) }
        var retained = failed
        if !failed.contains(.steps) { retained.remove(.activeEnergy) }
        let current = storedDays
        let energyHours = imported.unpairedEnergy.map {
            GoogleHealthMerge.hours(steps: [], energy: $0, from: from, until: min(until, now()), calendar: calendar,
                                    cachedStepOrigins: storedHours.compactMapValues(\.stepOrigin))
        }
        let hours = mergedHours(imported, from: from, until: until, today: today, calendar: calendar,
                                energyHours: energyHours, energyFailed: failed.contains(.activeEnergy))
        var new = imported.days
        let confirmed = Set(MetricSeries.allCases).subtracting(failed)
        if energyHours != nil || (!failed.contains(.steps) && failed.contains(.activeEnergy) && imported.hours != nil) {
            let byDay = Dictionary(grouping: hours.values.filter { $0.activeEnergy != nil }) {
                calendar.startOfDay(for: $0.start)
            }
            for index in new.indices {
                let activity = byDay[new[index].date] ?? []
                new[index].activeEnergy = activity.isEmpty ? nil : activity.compactMap(\.activeEnergy).reduce(0, +)
                new[index].setOrigins(activity.compactMap(\.energyOrigin), for: .activeEnergy)
            }
        }
        new = new.map { $0.sanitized() }
        let confirmedDays = new.filter { day in confirmed.contains(where: { day.hasMeasurement(for: $0) }) }
        let pulseFailed = updatesCurrent && imported.pulses == nil
        if confirmed.isEmpty && imported.pulses == nil {
            if updatesCurrent { syncWarning = partialNotice(failed, pulseFailed: pulseFailed, issue: imported.issue) }
            return .unchanged
        }
        let days: [DayMetrics]
        if confirmed.isEmpty {
            // Tagesreihen fehlgeschlagen. Der unabhängige Pulsabruf kann trotzdem erfolgreich sein.
            days = SyncStore.normalized(current, today: today, calendar: calendar)
        } else if case .merged(let values) = SyncStore.merge(old: current, new: new, failed: retained,
                                                            confirmedEmpty: true, today: today, calendar: calendar) {
            days = values
        } else {
            return .unchanged
        }
        let checkTime = now()
        let todayKey = CivilDay(today, in: calendar)
        let hasCurrentMeasurement = confirmedDays.contains { ($0.civilDay ?? CivilDay($0.date, in: calendar)) == todayKey }
        let fullyCurrent = updatesCurrent && hasCurrentMeasurement && failed.isEmpty && !pulseFailed
        let updated = fullyCurrent ? checkTime : lastUpdate
        var freshness = seriesFreshness
        if updatesCurrent {
            for series in confirmed {
                let latest = new.filter { $0.hasMeasurement(for: series) }
                    .map { $0.civilDay ?? CivilDay($0.date, in: calendar) }.max()
                freshness[series] = SeriesFreshness(checkedAt: checkTime, latestMeasurementDay: latest)
            }
        }
        var archive = archivedDays
        if let first = days.first?.date {
            for day in current where SyncStore.hasData(day) {
                if let projected = day.onCivilDay(in: calendar), projected.date < first, let key = projected.civilDay {
                    archive[key] = projected
                }
            }
            let archiveEnd = min(first, until)
            if from < archiveEnd, !confirmed.isEmpty,
               let count = calendar.dateComponents([.day], from: from, to: archiveEnd).day,
               let last = calendar.startOfDay(offsetBy: -1, from: archiveEnd),
               case .merged(let olderDays) = SyncStore.merge(
                old: archive.values.filter { $0.date >= from && $0.date < archiveEnd },
                new: new.filter { $0.date >= from && $0.date < archiveEnd },
                failed: retained, confirmedEmpty: true, today: last, keepDays: count, calendar: calendar
               ) {
                for day in olderDays {
                    guard let key = day.civilDay else { continue }
                    archive[key] = SyncStore.hasData(day) ? day : nil
                }
            }
        }
        let snapshot = SyncStore.Snapshot(days: archive.values.sorted { $0.date < $1.date } + days,
                                          updated: updated, source: DataSourceKind.google.rawValue,
                                          accountID: account, hours: Array(hours.values),
                                          historyThroughDay: through, historyGapDays: gaps.sorted(),
                                          dayTimeZone: calendar.timeZone.identifier, series: freshness,
                                          recentFailed: updatesCurrent ? failed : recentFailed,
                                          recentPulseFailed: updatesCurrent ? pulseFailed : recentPulseFailed)
        guard SyncStore.save(snapshot, to: cacheURL) else {
            syncWarning = "Die lokale Kopie konnte nicht gespeichert werden. Du siehst den letzten gespeicherten Stand."
            return .storageFailed
        }
        // Auch ein Rückimport kann die fehlende Vergleichsbasis für Today liefern.
        defer { publishWidgets() }

        storedDays = days
        archivedDays = archive
        displayTimeZone = calendar.timeZone
        storedHours = hours
        historyThrough = through
        historyGaps = gaps
        seriesFreshness = freshness
        lastUpdate = updated
        localCopyNote = nil
        if updatesCurrent {
            importCounts = Self.countSummary(imported.counts, failed: imported.failed)
            defaults.set(importCounts, forKey: "forma.google.lastCounts")
            latestRecentCheck = checkTime
            recentFailed = failed
            recentPulseFailed = pulseFailed
            syncWarning = failed.isEmpty && !pulseFailed ? nil : partialNotice(failed, pulseFailed: pulseFailed, issue: imported.issue)
        }
        return failed.isEmpty && !pulseFailed ? .updated : .partial(failed)
    }

    private func mergedHours(_ imported: GoogleHealthService.Import, from: Date, until: Date, today: Date,
                             calendar: Calendar, energyHours: [HourlyMetrics]?, energyFailed: Bool) -> [Date: HourlyMetrics] {
        var result = storedHours
        if let activity = imported.hours ?? energyHours {
            let byStart = Dictionary(activity.map { ($0.start, $0) }, uniquingKeysWith: { _, latest in latest })
            let previous = storedHours.keys.filter { $0 >= from && $0 < until }
            for start in Set(previous).union(byStart.keys) {
                guard var hour = byStart[start] ?? storedHours[start] else { continue }
                let old = storedHours[start]
                hour.steps = imported.hours == nil ? old?.steps : byStart[start]?.steps
                hour.stepOrigin = imported.hours == nil ? old?.stepOrigin : byStart[start]?.stepOrigin
                hour.activeEnergy = byStart[start]?.activeEnergy
                hour.energyOrigin = byStart[start]?.energyOrigin
                hour.heartRate = old?.heartRate
                hour.heartRateOrigin = old?.heartRateOrigin
                if energyFailed, hour.stepOrigin == nil || old?.energyOrigin == hour.stepOrigin {
                    hour.activeEnergy = old?.activeEnergy
                    hour.energyOrigin = old?.energyOrigin
                }
                result[start] = hour.hasMeasurement ? hour : nil
            }
        }
        if let pulses = imported.pulses {
            for start in Array(result.keys) where start >= today {
                guard var hour = result[start] else { continue }
                hour.heartRate = nil
                hour.heartRateOrigin = nil
                result[start] = hour.hasMeasurement ? hour : nil
            }
            for pulse in pulses {
                var hour = result[pulse.start] ?? pulse
                hour.heartRate = pulse.heartRate
                hour.heartRateOrigin = pulse.heartRateOrigin
                result[pulse.start] = hour
            }
        }
        let limit = calendar.startOfDay(offsetBy: 1, from: today) ?? .distantFuture
        return result.filter { $0.key < limit }
    }

    private func partialNotice(_ failed: Set<MetricSeries>, pulseFailed: Bool, issue: GoogleHealthError? = nil) -> String {
        let titles = (failed.map(\.title) + (pulseFailed ? ["Tagespuls"] : [])).sorted().joined(separator: ", ")
        let reason = issue?.errorDescription ?? "Ein Teil der Daten konnte gerade nicht geladen werden."
        return "\(reason) Betroffen: \(titles)."
    }

    private static func countSummary(_ counts: [GoogleHealthKind: Int], failed: Set<MetricSeries>) -> String {
        GoogleHealthKind.dailyImport.map { kind in
            let title = kind.series?.title ?? "Puls"
            if let series = kind.series, failed.contains(series) { return "\(title) Fehler" }
            return "\(title) \(counts[kind] ?? 0)"
        }.joined(separator: " · ")
    }

    private static func message(for error: any Error) -> String {
        (error as? GoogleHealthError)?.errorDescription ?? "Google Health ist gerade nicht erreichbar. Versuch es später erneut."
    }
}
