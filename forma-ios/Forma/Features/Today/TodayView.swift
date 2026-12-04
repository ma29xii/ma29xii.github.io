import SwiftUI

struct TodayView: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var ringEntrance = 0
    /// Kopf ist aus dem Bild gescrollt: die kleine Leiste mit den drei Werten erscheint.
    @State private var showsCompact = false
    /// Eingabe für den Morgen-Regler, solange sein Blatt offen ist.
    @State private var dialInput: MorgenReglerEingabe?
    @State private var briefing: MorningBriefing?
    /// Gemessene Breite des Kopfs; der Recovery-Bogen richtet sich danach.
    @State private var headerWidth: CGFloat = 358
    @AppStorage(TodayFocus.key) private var focusMode = false
    @State private var riverDetail: DayRiverModel.Kind?
    @AppStorage(DayModeStore.key) private var modeLog = ""
    @AppStorage(CoachQuiet.key) private var coachQuietLevel = CoachQuiet.Level.normal.rawValue
    /// Gewählter Tag; `nil` ist heute.
    @State private var selectedDay: Date?
    /// Richtung des Tageswechsels für den Übergang.
    @State private var slidesForward = true

    init() { TodayTile.migrateStorage() }

    var body: some View {
        let minute = Calendar.forma.dateInterval(of: .minute, for: .now)?.start ?? .now
        NavigationStack {
            TimelineView(.periodic(from: minute, by: 60)) { context in
                dashboard(at: context.date)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { modeMenu }
                ToolbarItem(placement: .topBarTrailing) { ProfileButton() }
            }
            .navigationDestination(for: RingKind.self) { kind in
                TodayRingPage(kind: kind, selectedDay: selectedDay)
            }
            .navigationDestination(item: $riverDetail) { kind in
                TodayRiverPage(kind: kind, selectedDay: selectedDay)
            }
        }
        .onChange(of: app.selectedTab, initial: true) { _, tab in
            if tab == .today, !reduceMotion { ringEntrance += 1 }
        }
        .onChange(of: canOpenMorningBriefing, initial: true) { _, canOpen in
            guard canOpen, briefing == nil else { return }
            let now = Date.now
            let shown = briefingStore?.string(forKey: MorningBriefing.shownDayKey) ?? ""
            if MorningBriefing.shouldOpen(at: now, shownDay: shown) {
                briefing = MorningBriefing(day: now.startOfDay)
            }
        }
        .sheet(isPresented: Binding(get: { dialInput != nil }, set: { if !$0 { dialInput = nil } })) {
            if let dialInput { NavigationStack { MorgenReglerView(eingabe: dialInput) } }
        }
        .fullScreenCover(item: $briefing) { briefing in
            MorningBriefingStory(day: briefing.day)
                .onAppear {
                    guard !FormaApp.isUITest else { return }
                    briefingStore?.set(MorningBriefing.dayKey(at: briefing.day), forKey: MorningBriefing.shownDayKey)
                }
        }
    }

    private var dayImages: SnapshotDayImages { SnapshotDayImages(hub: hub) }

    private var dayModeLog: DayModeLog { DayModeLog(encoded: modeLog) }

    private var modeMenu: some View {
        let current = dayModeLog.mode(on: .now)
        return Menu {
            Picker("Modus", selection: Binding(get: { current }, set: { DayModeStore.set($0) })) {
                ForEach(DayMode.allCases) { mode in Label(mode.title, systemImage: mode.systemImage).tag(mode) }
            }
        } label: {
            Image(systemName: current.systemImage).frame(width: 44, height: 44)
        }
        .accessibilityLabel("Modus")
        .accessibilityValue(current.title)
        .accessibilityIdentifier("today.daymode")
    }

    /// Wischen wechselt den Tag; vertikales Scrollen bleibt unberührt, weil nur klar waagerechte Gesten zählen.
    private func swipe(_ translation: CGSize, today: Date) {
        guard let step = DayPickerRules.swipeStep(dx: translation.width, dy: translation.height) else { return }
        let oldest = dayImages.oldest ?? today
        let next = DayPickerRules.step(selectedDay, by: step, today: today, oldest: oldest)
        guard next != selectedDay else { return }
        slidesForward = step > 0
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { selectedDay = next }
    }

    /// Kleiner Rücksprung, nur wenn ein anderer Tag als heute offen ist.
    private func backToToday(shown: Date, today: Date) -> some View {
        Button {
            slidesForward = true
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { selectedDay = nil }
        } label: {
            Text("\(DayPickerRules.title(for: shown, today: today)) · Heute")
                .font(.formaCaptionStrong)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Space.s3)
                .frame(minHeight: 44)
                .background(.thinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Zurück zu heute")
        .accessibilityValue(DayPickerRules.title(for: shown, today: today))
        .accessibilityIdentifier("today.day.today")
    }

    private var canOpenMorningBriefing: Bool {
        !FormaApp.isUITest && app.launchReady && scenePhase == .active && app.selectedTab == .today
            && !app.showProfile && !app.showCoach && !app.trainingHomeOpen && app.liveWorkout == nil
            && !app.isWorkoutSummaryActive
    }

    private var briefingStore: UserDefaults? {
        hub.isSample ? UserDefaults(suiteName: "forma.preview.morningBriefing") : .standard
    }

    private func dashboard(at now: Date) -> some View {
        let today = now.startOfDay
        let recent = hub.days
        let shown = DayPickerRules.shown(selectedDay, today: today, oldest: dayImages.oldest ?? today)
        let isToday = shown == today
        let mode = dayModeLog.mode(on: shown)
        let day = dayImages.metrics(on: shown) ?? DayMetrics(date: shown)
        let snapshot = isToday ? DashboardDay(day: day, history: recent) : hub.dashboardDay(on: shown, today: today)
        let period = WeeklyInsight.displayPeriod(at: now)
        let hours = hub.isSample ? HourlyMetrics.samples(for: day) : (isToday ? hub.hours : [])
        let signals = DaySignals(day: day, hours: hours, history: snapshot.history)

        let scroll = ScrollView {
            VStack(alignment: .leading, spacing: Space.gap) {
                sourceStatus
                header(snapshot)
                    .id(ringEntrance)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { headerWidth = $0 }
                    .onGeometryChange(for: Bool.self) { $0.frame(in: .named(Self.scrollSpace)).maxY < 8 } action: { gone in
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { showsCompact = gone }
                    }
                    .contextMenu {
                        Button("Aktualisieren", systemImage: "arrow.clockwise") {
                            Task { await hub.refresh() }
                        }
                        Button(focusMode ? "Alle Kacheln zeigen" : "Nur das Nächste", systemImage: focusMode ? "square.grid.2x2" : "scope") {
                            focusMode.toggle()
                        }
                    }
                    .padding(.bottom, Space.s2)
                if let note = mode.note {
                    Label(note, systemImage: mode.systemImage)
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityIdentifier("today.daymode.note")
                }
                if isToday && focusMode && !mode.pausesGoals {
                    TodayNextOnly(bedtime: nextBedtime(at: now),
                                  streakDays: GoalStreak.current(
                                    endingAt: now, history: recent, forgiving: true,
                                    pausedDays: dayModeLog.pausedDays(from: today.adding(days: -60), to: today)).days)
                } else {
                    if isToday && !mode.pausesGoals { NextActionStrip() }
                    DayRiver(signals: signals, now: now) { kind in
                        if kind == .meal { app.selectTab(.food) } else { riverDetail = kind }
                    }
                    InlineTileStack<TodayTile, AnyView>(storageKey: TodayTile.storageKey) { kind in
                        tile(kind, snapshot: snapshot, recent: recent, hours: hours, signals: signals, period: period)
                    }
                    .environment(\.flatCards, true)
                    .environment(\.cardInset, EnvironmentValues.flatCardInset)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: period)
            .padding(.horizontal, Space.page)
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s6)
        }
        .refreshable { await hub.refresh() }
        .coordinateSpace(.named(Self.scrollSpace))
        .id(shown)
        .transition(reduceMotion ? .opacity : .push(from: slidesForward ? .trailing : .leading))

        return ZStack { scroll }
            .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { swipe($0.translation, today: today) })
            .overlay(alignment: .topLeading) {
                if showsCompact { compactBar(snapshot).padding(.leading, Space.page).padding(.top, Space.s2) }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isToday {
                    backToToday(shown: shown, today: today)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.s1)
                }
            }
            .background {
                // Läuft nur, solange Today vorn liegt; sonst kein Zeitgeber und kein Akkuverbrauch. Im UI-Rundgang aus: die laufende Animation hält XCUITest auf.
                if isToday, !FormaApp.isUITest, app.selectedTab == .today, scenePhase == .active, !app.showCoach, !app.showProfile {
                    BodyWeatherScreenBackground(wetter: TodayWeather.make(snapshot: snapshot, stress: signals.stress))
                        .ignoresSafeArea()
                }
            }
            .formaScreen(tint: snapshot.recovery.map(Theme.recovery))
    }

    private static let scrollSpace = "todayScroll"

    /// Beim Runterscrollen bleiben Recovery, Strain und Sleep klein und linksbündig oben stehen, auf echtem Glas.
    private func compactBar(_ snapshot: DashboardDay) -> some View {
        let kinds: [RingKind] = [.recovery, .strain, .sleep]
        return FormaGlassGroup {
            HStack(spacing: Space.s3) {
                ForEach(kinds, id: \.self) { kind in
                    let value = snapshot.value(for: kind)
                    HStack(spacing: Space.s1) {
                        Circle().fill(DashboardRing.tint(kind: kind, value: value)).frame(width: 8, height: 8)
                        Text(value.map { "\($0)" } ?? "–")
                            .font(.formaCaptionStrong.monospacedDigit())
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
            }
            .padding(.horizontal, Space.s4)
            .frame(minHeight: 36)
            .formaGlass(in: Capsule(), interactive: false)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kinds.map { kind in
            "\(kind.title) " + DashboardRing.spokenValue(kind: kind, value: snapshot.value(for: kind))
        }.joined(separator: ", "))
        .accessibilityIdentifier("today.compact")
    }

    /// Bettzeit des nächsten Schlaffensters für das Band „noch 40 Min bis Bettzeit“.
    private func nextBedtime(at now: Date) -> Date? {
        let plan = SleepPlanner.load(in: FoodSettings.store(isSample: hub.isSample))
        return plan.nextWindow(after: now, sleepNeed: hub.sleepNeed(for: plan).tonight)?.bed
    }

    // MARK: Karten

    private func tile(_ kind: TodayTile, snapshot: DashboardDay, recent: [DayMetrics], hours: [HourlyMetrics],
                      signals: DaySignals, period: WeeklyInsight.Period?) -> AnyView {
        switch kind {
        case .bodyWeather:
            return AnyView(BodyWeatherTile(wetter: TodayWeather.make(snapshot: snapshot, stress: signals.stress)))
        case .morningDial:
            let input = MorgenReglerEingabe(heute: snapshot.day, historie: snapshot.history)
            return AnyView(DashboardCard { MorgenReglerKachel(eingabe: input) { dialInput = input }.cardPadding() }
                .accessibilityIdentifier("today.morningdial"))
        case .illness:
            // Nur mit genug Nächten; die Karte nennt Stufe, Sicherheit und mögliche harmlose Gründe.
            guard let assessment = IllnessAssessment.current(day: snapshot.day, history: snapshot.history) else {
                return AnyView(EmptyView())
            }
            return AnyView(IllnessAssessmentSection(assessment: assessment))
        case .alcoholEffect:
            return AnyView(AlcoholEffectCard())
        case .recoveryIndex:
            guard !hub.isSample, RecoveryIndex.summary(days: hub.longDays, endingAt: .now) != nil else {
                return AnyView(EmptyView())
            }
            return AnyView(RecoveryIndexCard())
        case .energyCurve:
            return AnyView(EnergyCurveTile(sleepDebtHours: snapshot.sleepDebt / 3600))
        case .coach:
            // Einstellung Coach → Kommentare auf Today: Hinweis = 0, wichtig = 1 (niedrige Recovery).
            let priority = (snapshot.recovery ?? 100) < 34 ? 1 : 0
            guard CoachQuiet.shows(priority: priority, CoachQuiet.Level(rawValue: coachQuietLevel) ?? .normal) else {
                return AnyView(EmptyView())
            }
            return AnyView(coachLine(snapshot))
        case .readiness:
            return AnyView(ReadinessTile(snapshot: snapshot))
        case .bodySignals:
            // Ohne Nachtwerte nimmt die Karte keinen Platz ein.
            guard IllnessSignal.evaluate(day: snapshot.day, history: snapshot.history) != nil else { return AnyView(EmptyView()) }
            return AnyView(BodySignalsTile(snapshot: snapshot, history: hub.dashboardHistory(recent: recent)))
        case .sleepDebt:
            guard SleepDebtInfo.make(history: snapshot.history + [snapshot.day]) != nil else { return AnyView(EmptyView()) }
            return AnyView(SleepDebtTile(snapshot: snapshot))
        case .calmTime:
            return AnyView(CalmTimeTile(signals: signals, history: hub.dashboardHistory(recent: recent)))
        case .streak:
            return AnyView(StreakTile(today: snapshot.day.date, history: hub.dashboardHistory(recent: recent)))
        case .healthMonitor:
            return AnyView(HealthMonitor(snapshot: snapshot))
        case .stress:
            return AnyView(StressMonitorCard(signals: signals, history: hub.dashboardHistory(recent: recent)))
        case .energy:
            return AnyView(EnergyTile(signals: signals))
        case .weekly:
            // Nur im Zeitfenster Sonntagabend bis Montagmittag; sonst nimmt die Karte keinen Platz ein.
            guard let period else { return AnyView(EmptyView()) }
            return AnyView(WeeklyRecapLink(period: period).transition(.opacity))
        case .periodReview:
            return AnyView(PeriodReviewTile())
        case .mission:
            return AnyView(WeeklyMissionCard(days: hub.days, now: .now))
        case .autoWorkout:
            return AnyView(AutoWorkoutCard())
        case .weekPlan:
            return AnyView(WeekPlanTile(recovery: snapshot.recovery, sleepDebtHours: snapshot.sleepDebt / 3600,
                                        historyDays: recent.count))
        case .experiment:
            return AnyView(TodayExperimentCard())
        case .morningBriefing:
            return AnyView(MorningBriefingTile(snapshot: snapshot) { briefing = MorningBriefing(day: Date.now.startOfDay) })
        case .metrics:
            return AnyView(steps(snapshot, hours: hours))
        case .sleepPlan:
            return AnyView(SleepPlanCard())
        case .hydration:
            return AnyView(TodayWaterCard(day: snapshot.day.date).foodSettingsStore().id(hub.isSample))
        }
    }

    // MARK: Status

    @ViewBuilder private var sourceStatus: some View {
        if hub.isSample {
            SampleDataBadge()
        }
    }

    /// Schlafschuld als kurze Zeile unter der Schlaf-Kapsel, erst ab 15 Minuten.
    /// Kurz und einzeilig unter SLEEP, z. B. „−1:19 h“; VoiceOver liest die Langform.
    nonisolated static func debtNote(_ debt: TimeInterval) -> String? {
        debt >= 15 * 60 ? "−\(RingDetailView.clock(debt)) h" : nil
    }

    // MARK: Kopf

    /// Recovery groß in der Mitte, Strain und Sleep als Kapseln daneben, etwas tiefer gesetzt.
    /// Bei großer Schrift steht Recovery allein oben und die Kapseln darunter, statt alles zu stauchen.
    @ViewBuilder private func header(_ snapshot: DashboardDay) -> some View {
        let stacked = Self.stacksHeader(width: headerWidth, largeText: typeSize >= .xxLarge)
        // Ohne Score (braucht Aktivität des Vortags) steht unter dem Ring die gemessene Dauer.
        let debt = snapshot.day.sleep == nil ? nil
            : (snapshot.sleepDurationWithoutScore.map { "\(RingDetailView.clock($0)) h" } ?? Self.debtNote(snapshot.sleepDebt))
        let strain = side(.strain, snapshot, band: snapshot.recovery.map { ScoreEngine.target(recovery: $0) },
                          note: nil, delay: 0.08)
        let recovery = gauge(.recovery, snapshot) {
            DashboardRing(kind: .recovery, value: snapshot.recovery,
                          size: stacked ? min(184, headerWidth) : Self.recoverySize(width: headerWidth))
        }
        let sleep = side(.sleep, snapshot, band: nil, note: debt, delay: 0.16)
        if stacked {
            VStack(spacing: Space.s4) {
                recovery
                HStack(alignment: .top, spacing: Space.s4) {
                    strain
                    sleep
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            HStack(alignment: .top, spacing: 0) {
                strain
                recovery.frame(width: Self.recoverySize(width: headerWidth))
                sleep
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func side(_ kind: RingKind, _ snapshot: DashboardDay, band: ClosedRange<Int>?, note: String?,
                      delay: Double) -> some View {
        gauge(kind, snapshot) {
            VStack(spacing: Space.s2) {
                DashboardRing(kind: kind, value: snapshot.value(for: kind), size: 104, band: band, delay: delay)
                Text(kind.title)
                    .font(.formaLabel)
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let note {
                    Text(note)
                        .font(.formaMicro)
                        .monospacedDigit()
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.top, typeSize >= .xxLarge ? 0 : Space.s5)
        }
        .frame(maxWidth: .infinity)
    }

    /// Native Navigation behält den Zustand auch während einer Synchronisierung.
    private func gauge<Content: View>(_ kind: RingKind, _ snapshot: DashboardDay,
                                      @ViewBuilder label: () -> Content) -> some View {
        NavigationLink(value: kind) {
            label()
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(snapshot.spokenValue(for: kind))
        .accessibilityHint("Öffnet die Details")
        .accessibilityIdentifier("ring." + kind.rawValue)
    }

    /// Zwei Zeilen (Recovery oben, Kapseln darunter), sobald nebeneinander keine 80 pt je Kapsel bleiben
    /// oder die Schrift groß ist. 292 = Mindestbogen 132 + 2 × 80.
    nonisolated static func stacksHeader(width: CGFloat, largeText: Bool) -> Bool {
        largeText || width < 132 + 2 * 80
    }

    /// Recovery bleibt die Hauptsache: bis 184 pt, links und rechts aber immer 80 pt für die Kapseln.
    nonisolated static func recoverySize(width: CGFloat) -> CGFloat {
        min(184, max(132, width - 2 * 80))
    }

    // MARK: Coach-Zeile

    private func coachLine(_ snapshot: DashboardDay) -> some View {
        let sentence = TodayInsight.sentence(for: snapshot)
        return Button {
            app.openCoach(with: "Was bedeutet das für meinen Tag? \(sentence)")
        } label: {
            // Gleiche Kartenform wie alle anderen: eine Form-Sprache auf dem ganzen Bildschirm.
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack(spacing: Space.s3) {
                        Image(systemName: "sparkle")
                            .font(.body.weight(.medium))
                            .foregroundStyle(DashboardRing.tint(kind: .recovery, value: snapshot.recovery))
                        Text(sentence)
                            .font(.system(.body))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    RingChips(snapshot: snapshot)
                }
                .cardPadding()
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.formaCard)
        .accessibilityLabel("Coach")
        .accessibilityValue(sentence)
        .accessibilityHint("Öffnet den Coach")
        .accessibilityIdentifier("today.insight")
    }

    // MARK: Schritte

    /// Schritte als Halbkreis aus Strichen: gefüllt bis zum Tagesziel vom Coach; ohne Ziel nur der Wert.
    private func steps(_ snapshot: DashboardDay, hours: [HourlyMetrics]) -> some View {
        let goal = dayModeLog.mode(on: snapshot.day.date).pausesGoals ? nil : hub.stepGoalToday
        let value = snapshot.day.steps
        return NavigationLink {
            StepsDetail(snapshot: snapshot, hours: hours)
        } label: {
            DashboardCard {
                VStack(spacing: Space.s2) {
                    DashboardHeading(title: "Schritte")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ZStack(alignment: .bottom) {
                        StepArcView(fraction: Self.stepFraction(steps: value, goal: goal))
                            .frame(width: 220, height: 110)
                        VStack(spacing: 0) {
                            Text(value.map { Format.number($0) } ?? "–")
                                .font(.formaDisplay)
                                .foregroundStyle(value == nil ? Theme.textSecondary : Theme.textPrimary)
                                .formaNumberTransition(value ?? 0)
                            if let goal {
                                Text("von \(Format.number(Double(goal)))")
                                    .font(.formaCaption)
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .cardPadding()
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.formaCard)
        .accessibilityLabel("Schritte")
        .accessibilityValue(Self.spokenSteps(steps: value, goal: goal))
        .accessibilityIdentifier("today.steps")
    }

    /// Anteil am Ziel; ohne Ziel oder ohne Messung kein Fortschritt.
    nonisolated static func stepFraction(steps: Double?, goal: Int?) -> Double {
        guard let steps, let goal, goal > 0 else { return 0 }
        return max(0, steps / Double(goal))
    }

    nonisolated static func spokenSteps(steps: Double?, goal: Int?) -> String {
        guard let steps else { return "Keine Messung" }
        let value = Format.number(steps)
        return goal.map { "\(value) von \(Format.number(Double($0)))" } ?? value
    }
}

/// Strich-Halbkreis mit Hochzählen beim Erscheinen.
private struct StepArcView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0.0
    let fraction: Double

    var body: some View {
        TickArc(fraction: shown, color: Theme.strain)
            .onChange(of: fraction, initial: true) { _, latest in
                withAnimation(reduceMotion ? nil : .spring(response: 0.9, dampingFraction: 0.85)) { shown = latest }
            }
            .accessibilityHidden(true)
    }
}

/// Detailseite zu einer Marke im Tagesfluss: Schlaf und Training öffnen den jeweiligen Ring, Stress den Stress Monitor.
private struct TodayRiverPage: View {
    @Environment(DataHub.self) private var hub
    let kind: DayRiverModel.Kind
    let selectedDay: Date?

    var body: some View {
        let today = Date.now.startOfDay
        let recent = hub.days
        let shown = DayPickerRules.shown(selectedDay, today: today, oldest: SnapshotDayImages(hub: hub).oldest ?? today)
        let snapshot = hub.dashboardDay(on: shown, today: today)
        let history = hub.dashboardHistory(recent: recent).filter { $0.date <= shown }
        let day = snapshot.day
        let hours = shown == today ? hub.hours : []
        switch kind {
        case .sleep:
            RingDetailView(kind: .sleep, snapshot: snapshot, history: history)
        case .workout:
            RingDetailView(kind: .strain, snapshot: snapshot, history: history)
        case .stress, .meal:
            StressDetail(signals: DaySignals(day: day, hours: hub.isSample ? HourlyMetrics.samples(for: day) : hours,
                                             history: snapshot.history),
                         history: history)
        }
    }
}

private struct TodayRingPage: View {
    @Environment(DataHub.self) private var hub
    let kind: RingKind
    let selectedDay: Date?

    var body: some View {
        let today = Date.now.startOfDay
        let recent = hub.days
        let shown = DayPickerRules.shown(selectedDay, today: today, oldest: SnapshotDayImages(hub: hub).oldest ?? today)
        let snapshot = hub.dashboardDay(on: shown, today: today)
        let history = hub.dashboardHistory(recent: recent).filter { $0.date <= shown }
        RingDetailView(kind: kind, snapshot: snapshot, history: history)
    }
}
