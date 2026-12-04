import AVFoundation
import SwiftUI
import UserNotifications
import UIKit

/// Zeile in den Einstellungen: Symbol im Graphit-Feld, Titel, Wert rechts.
struct SettingsRow: View {
    let title: String
    let systemImage: String
    var detail: String? = nil
    var dot: Color? = nil
    var external = false

    var body: some View {
        HStack(spacing: Space.s3) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.cardRaised))
                .accessibilityHidden(true)
            Text(title).foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s2)
            if let dot {
                Circle().fill(dot).frame(width: 12, height: 12).accessibilityHidden(true)
            }
            if let detail {
                // Kein lineLimit: bei AX5 muss der Wert umbrechen dürfen statt abgeschnitten zu werden.
                Text(detail).font(.formaBody).foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if external {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textQuaternary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
    }
}

// MARK: Datenquellen

struct SettingsSourcesPage: View {
    var focus: String?
    @Environment(DataHub.self) private var hub
    @AppStorage(BackgroundRefresh.plannedKey) private var refreshPlanned = 0.0
    @AppStorage(BackgroundRefresh.errorKey) private var refreshError = ""
    @AppStorage(BackgroundRefresh.attemptKey) private var refreshAttempt = 0.0
    @State private var confirmDisconnect = false

    var body: some View {
        let status = GoogleStatus(hub.google, refreshing: !hub.isSample && hub.isLoading)
        ScrollViewReader { proxy in
            Form {
                Section {
                    HStack(spacing: Space.s3) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.cardRaised))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Google Health").font(.formaRowTitle)
                            HStack(spacing: 6) {
                                Circle().fill(status.tone.color).frame(width: 7, height: 7).accessibilityHidden(true)
                                Text(status.title).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            }
                        }
                        Spacer(minLength: Space.s2)
                        if status.isBusy { ProgressView() }
                    }
                    .frame(minHeight: 52)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("profile.google.status")
                    .id(SettingsID.google)

                    if let note = hub.syncNote, status.tone != .problem {
                        Text(note).font(.formaCaption).foregroundStyle(Theme.warning)
                    }
                    if let detail = status.detail {
                        Text(detail)
                            .font(.formaCaption)
                            .foregroundStyle(status.tone == .problem ? Theme.warning : Theme.textSecondary)
                    }
                    if case .connected = hub.google, !hub.isSample, let updated = hub.lastUpdate {
                        HStack {
                            Text("Zuletzt aktualisiert")
                            Spacer(minLength: Space.s2)
                            Text(ProfileText.stamp(updated, now: .now)).foregroundStyle(Theme.textSecondary)
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("settings.sources.lastUpdate")
                        .id(SettingsID.lastUpdate)
                    }
                    connectionRows
                    if case .connected = hub.google, hub.importCounts != nil || hub.historyProgress != nil {
                        DisclosureGroup("Diagnose") {
                            Text([hub.importCounts, hub.historyProgress].compactMap { $0 }.joined(separator: "\n"))
                                .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                                .accessibilityIdentifier("profile.google.counts")
                        }
                    }
                } header: {
                    Text("Google Health").formaLabelStyle()
                }
                .listRowBackground(Theme.card)

                if !hub.isSample {
                    Section {
                        appleHealthRows
                    } header: {
                        Text("Apple Health").formaLabelStyle()
                    }
                    .listRowBackground(Theme.card)

                    if case .connected = hub.appleHealth {
                        Section {
                            ForEach(MetricGroup.allCases) { group in priorityRow(group) }
                        } header: {
                            Text("Vorrang").formaLabelStyle()
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .center) }
            }
        }
        .formaScreen()
        .navigationTitle(SettingsSection.sources.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Google Health trennen?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Trennen", role: .destructive) { hub.disconnectGoogle() }
        } message: {
            Text("Health liest dann keine neuen Werte mehr. Du kannst jederzeit wieder verbinden.")
        }
    }

    /// Apple Health unabhängig von Google: eigener Status, eigener Abgleich, eigenes Trennen.
    @ViewBuilder private var appleHealthRows: some View {
        let status = hub.appleHealth
        HStack {
            Text(appleTitle(status)).font(.formaCaption).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Space.s2)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.applehealth.status")
        switch status {
        case .unavailable:
            Text("Direkter Zugriff ist in diesem Build nicht freigeschaltet (kostenlose Apple-ID). Über einen Kurzbefehl geht es trotzdem.")
                .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                .accessibilityIdentifier("profile.applehealth.unavailable")
        case .disconnected:
            Button {
                Task { await hub.connectAppleHealth() }
            } label: {
                Label("Apple Health verbinden", systemImage: "link")
            }
            .accessibilityIdentifier("profile.applehealth.connect")
        case .connected, .problem:
            if case .problem(let message) = status {
                Text(message).font(.formaCaption).foregroundStyle(Theme.warning)
            }
            Button {
                Task { await hub.refreshHealthKit() }
            } label: {
                Label("Jetzt abgleichen", systemImage: "arrow.triangle.2.circlepath")
            }
            Button("Apple Health trennen", role: .destructive) { hub.disconnectAppleHealth() }
        }
        // Weg ohne Entitlement: ein täglicher Kurzbefehl übergibt die Werte.
        NavigationLink {
            HealthBridgeSetup()
        } label: {
            Label(LocalizedStringKey(hub.bridge.lastImport == nil ? "Per Kurzbefehl einrichten" : "Kurzbefehl-Übergabe"), systemImage: "arrow.triangle.branch")
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("profile.applehealth.bridge")
    }

    private func appleTitle(_ status: DataHub.AppleHealthStatus) -> String {
        switch status {
        case .unavailable: String(localized: "Nicht freigeschaltet")
        case .disconnected: String(localized: "Nicht verbunden")
        case .connected(let last): last.map { String(localized: "Verbunden · abgeglichen \(ProfileText.stamp($0, now: .now))") } ?? String(localized: "Verbunden")
        case .problem: String(localized: "Problem beim Abgleich")
        }
    }

    private func priorityRow(_ group: MetricGroup) -> some View {
        Picker(group.title, selection: Binding(
            get: { hub.appleFirst.contains(group) },
            set: { hub.setApple(first: $0, for: group) }
        )) {
            Text("Google Health").tag(false)
            Text("Apple Health").tag(true)
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("profile.priority.\(group.rawValue)")
    }

    @ViewBuilder private var connectionRows: some View {
        switch hub.google {
        case .connected:
            if !hub.isSample, !hub.isLoading, let lastCheck = hub.lastGoogleCheck,
               lastCheck != hub.lastUpdate || !hub.hasGoogleMeasurementsForToday {
                VStack(alignment: .leading, spacing: Space.s1) {
                    if lastCheck != hub.lastUpdate {
                        Text("Letzter Abruf · \(ProfileText.stamp(lastCheck, now: .now))")
                    }
                    if !hub.hasGoogleMeasurementsForToday {
                        Text("Für heute sind noch keine Messwerte verfügbar.")
                    }
                }
                .font(.formaCaption)
                .foregroundStyle(Theme.textSecondary)
            }
            Button {
                if hub.isSample {
                    hub.preferredSource = .google
                } else {
                    Task { await hub.refresh() }
                }
            } label: {
                Label(LocalizedStringKey(hub.isSample ? "Echte Daten anzeigen" : "Jetzt aktualisieren"),
                      systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(hub.isLoading)
            .id(SettingsID.refresh)
            if let plan = ProfileText.backgroundPlan(
                planned: refreshPlanned > 0 ? Date(timeIntervalSince1970: refreshPlanned) : nil,
                error: refreshError,
                attempt: refreshAttempt > 0 ? Date(timeIntervalSince1970: refreshAttempt) : nil) {
                DisclosureGroup("Hintergrundaktualisierung") {
                    Text(plan.text)
                        .font(.formaCaption)
                        .foregroundStyle(plan.isProblem ? Theme.warning : Theme.textSecondary)
                        .accessibilityIdentifier("profile.refresh.plan")
                }
                .id(SettingsID.backgroundRefresh)
            }
            Button("Google Health trennen", role: .destructive) { confirmDisconnect = true }
        case .disconnected, .failed:
            Button {
                Task {
                    await hub.connectGoogle()
                    if case .connected = hub.google, hub.isSample { hub.preferredSource = .google }
                }
            } label: {
                Label("Mit Google Health verbinden", systemImage: "link")
            }
        case .connecting, .notConfigured:
            EmptyView()
        }
    }
}

// MARK: Mitteilungen

struct SettingsNotificationsPage: View {
    var focus: String?
    @Environment(DataHub.self) private var hub
    @Environment(\.openURL) private var openURL
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @AppStorage(CoachNotifier.bedtimeKey) private var bedtimeReminder = true

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Section {
                    if notificationStatus == .notDetermined {
                        Button {
                            Task {
                                _ = await CoachNotifier.requestPermission()
                                notificationStatus = await CoachNotifier.authorizationStatus()
                            }
                        } label: {
                            SettingsRow(title: "Mitteilungen erlauben", systemImage: "bell")
                        }
                        .id(SettingsID.permission)
                    } else {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            SettingsRow(title: "Mitteilungen", systemImage: "bell",
                                        detail: ProfileText.notifications(notificationStatus), external: true)
                        }
                        .id(SettingsID.permission)
                    }
                    Toggle("Bettzeit-Erinnerung", isOn: $bedtimeReminder)
                        .accessibilityIdentifier("profile.notify.bedtime")
                        .id(SettingsID.bedtime)
                } header: {
                    Text("Mitteilungen").formaLabelStyle()
                }
                .listRowBackground(Theme.card)
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .center) }
            }
        }
        .formaScreen()
        .navigationTitle(SettingsSection.notifications.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { notificationStatus = await CoachNotifier.authorizationStatus() }
        .onChange(of: bedtimeReminder) { _, _ in hub.profileChanged() }
    }
}

// MARK: Coach

struct SettingsCoachPage: View {
    var focus: String?
    @AppStorage(CoachNotifier.morningKey) private var morningReport = true
    @AppStorage(CoachNotifier.detailsKey) private var notificationValues = false
    @AppStorage("forma.coach.captions") private var captions = true
    @AppStorage(IllnessHintNotifier.enabledKey) private var illnessHint = true
    @State private var showsKey = false
    @State private var showsHevy = false
    @State private var showsMemory = false

    @State private var voice: (name: String?, hint: String?) = (nil, nil)
    @State private var confirmsForget = false

    /// Gewählte Coach-Stimme und, falls keine gute deutsche Männerstimme da ist, der Hinweis zum Laden (einmal beim Öffnen).
    private static func loadVoice() -> (name: String?, hint: String?) {
        let candidates = AVSpeechSynthesisVoice.speechVoices().map(CoachVoice.candidate)
        let chosen = CoachVoice.pick(from: candidates, preferred: UserDefaults.standard.string(forKey: CoachVoice.overrideKey))
        return (chosen?.name, CoachVoice.upgradeHint(candidates: candidates))
    }

    var body: some View {
        Form {
            Section {
                Button { showsKey = true } label: {
                    SettingsRow(title: "Coach-Schlüssel", systemImage: "key")
                }
                .accessibilityIdentifier("settings.coach.key")
                Button { showsHevy = true } label: {
                    SettingsRow(title: "Hevy", systemImage: "dumbbell", detail: HevySettings.isConnected ? "Verbunden" : nil)
                }
                .accessibilityIdentifier("settings.coach.hevy")
                .id(SettingsID.hevy)
            }
            .listRowBackground(Theme.card)

            Section {
                SettingsRow(title: "Stimme", systemImage: "waveform", detail: voice.name ?? "Systemstimme")
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("settings.coach.voice")
                if let hint = voice.hint {
                    Text(hint).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                }
            }
            .listRowBackground(Theme.card)

            Section {
                Button { showsMemory = true } label: {
                    SettingsRow(title: "Was der Coach über dich weiß", systemImage: "brain.head.profile")
                }
                .accessibilityIdentifier("settings.coach.memory")
                Button(role: .destructive) { confirmsForget = true } label: {
                    SettingsRow(title: "Coach-Gedächtnis zurücksetzen", systemImage: "arrow.counterclockwise")
                }
                .accessibilityIdentifier("settings.coach.forget")
            } footer: {
                // shortcut: Text muss zur Coach-Anfrage passen (CoachChat), bei Änderung dort mitziehen.
                Text("An den KI-Anbieter gehen deine Frage, die Tageswerte, die der Coach dafür braucht (zum Beispiel Schlaf, Puls, Training), und dein persönlicher Kontext: Profil, Ziele, Trends, letzte Trainings, gemerkte Sätze und Gewohnheiten. Mit Beispieldaten geht nichts hinaus.")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Untertitel im Anruf", isOn: $captions)
                    .accessibilityIdentifier("settings.coach.captions")
                    .id(SettingsID.captions)
            } header: {
                Text("Anruf").formaLabelStyle()
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Coach am Morgen", isOn: $morningReport)
                    .accessibilityIdentifier("profile.notify.morning")
                    .id(SettingsID.morning)
                Toggle("Werte in der Mitteilung", isOn: $notificationValues)
                    .accessibilityIdentifier("profile.notify.values")
                    .id(SettingsID.values)
                Toggle("Hinweis bei Abweichung der Körpersignale", isOn: $illnessHint)
                    .accessibilityIdentifier("settings.coach.illnesshint")
            } header: {
                Text("Mitteilungen").formaLabelStyle()
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .task { voice = Self.loadVoice() }
        .confirmationDialog("Coach-Gedächtnis zurücksetzen?", isPresented: $confirmsForget, titleVisibility: .visible) {
            Button("Zurücksetzen", role: .destructive) { CoachLearning.forget() }
        } message: {
            Text("Der Coach vergisst deine gelernten Gewohnheiten und alle gemerkten Sätze. Das lässt sich nicht rückgängig machen.")
        }
        .navigationDestination(isPresented: $showsKey) { CoachKeyView() }
        .navigationDestination(isPresented: $showsHevy) { HevyConnectView() }
        .navigationDestination(isPresented: $showsMemory) { CoachMemoryView() }
        .navigationTitle(SettingsSection.coach.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: Food & Ziele

/// Öffnet die vorhandenen Kalorien- und Makroziele; das Kalorienziel kommt aus denselben Profilwerten wie in Food.
struct SettingsFoodPage: View {
    var focus: String?
    @AppStorage("forma.birthYear") private var birthYear = 0
    @AppStorage("forma.sex") private var sex = BiologicalSex.unknown.rawValue
    @AppStorage(FoodSettings.bodyWeightKey) private var weight = 0.0
    @AppStorage(FoodGoal.heightKey) private var height = 0.0
    @AppStorage(MealPlanSettings.mealsKey) private var meals = MealPlanSettings.defaultMeals
    @AppStorage(FoodSettings.fastHoursKey) private var fastHours = 16.0
    @State private var showGoals = false

    var body: some View {
        let goal = FoodGoal.forDay(.now, birthYear: birthYear, weight: weight, height: height, sex: sex, activeEnergy: nil)
        Form {
            Section {
                Button { showGoals = true } label: {
                    SettingsRow(title: "Ziele", systemImage: "target")
                }
                .accessibilityIdentifier("settings.food.goals")
                .id(SettingsID.foodGoals)
            }
            .listRowBackground(Theme.card)

            Section {
                Picker("Mahlzeiten pro Tag", selection: Binding(
                    get: { MealPlanSettings.clamp(meals) }, set: { meals = MealPlanSettings.clamp($0) })) {
                    ForEach(Array(MealPlanSettings.range), id: \.self) { Text(MealPlanSettings.title($0)).tag($0) }
                }
                .accessibilityIdentifier("settings.food.meals")
                .frame(minHeight: 44)
                .id(SettingsID.meals)
                Stepper(value: $fastHours, in: FoodSettings.fastRange, step: 1) {
                    HStack {
                        Text("Fastenfenster")
                        Spacer(minLength: Space.s2)
                        Text("\(Int(fastHours.rounded())) h").foregroundStyle(Theme.textSecondary)
                    }
                }
                .accessibilityIdentifier("settings.food.fasting")
                .frame(minHeight: 44)
                .id(SettingsID.fasting)
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle(SettingsSection.food.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showGoals) {
            FoodGoalsView(target: goal.target, proteinAuto: goal.proteinGrams, carbsAuto: goal.carbGrams)
        }
    }
}

// MARK: Training & Schlaf

struct SettingsTrainingPage: View {
    var focus: String?
    @Environment(DataHub.self) private var hub
    @State private var showSleepPlan = false

    var body: some View {
        Form {
            Section {
                Button { showSleepPlan = true } label: {
                    SettingsRow(title: "Schlafplan", systemImage: "moon.zzz")
                }
                .accessibilityIdentifier("settings.training.sleepPlan")
                .id(SettingsID.sleepPlan)
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle(SettingsSection.training.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showSleepPlan) {
            SleepPlanView(store: FoodSettings.store(isSample: hub.isSample))
        }
    }
}

// MARK: Allgemein

struct SettingsGeneralPage: View {
    var focus: String?
    @AppStorage(Calendar.weekStartKey) private var weekStart = Calendar.defaultWeekStart
    @AppStorage(TodayFocus.key) private var todayFocus = false
    @AppStorage(HealthMonitor.layoutKey) private var vitalsLayout = MeasurementTileLayout.columns
    @AppStorage("forma.tiles.ring.layout") private var ringLayout = MeasurementTileLayout.cards

    var body: some View {
        Form {
            Section {
                Picker("Wochenstart", selection: $weekStart) {
                    Text("Montag").tag(2)
                    Text("Sonntag").tag(1)
                }
                .accessibilityIdentifier("profile.weekStart")
                .id(SettingsID.weekStart)
            } header: {
                Text("Allgemein").formaLabelStyle()
            }
            .listRowBackground(Theme.card)

            Section {
                DayModePicker()
                    .frame(minHeight: 44)
                    .id(SettingsID.dayMode)
            } header: {
                Text("Modus").formaLabelStyle()
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Heute: nur das Nächste", isOn: $todayFocus)
                    .accessibilityIdentifier("settings.general.todayFocus")
                    .frame(minHeight: 44)
                    .id(SettingsID.todayFocus)
                layoutPicker("Gesundheitswerte", selection: $vitalsLayout, id: "settings.general.vitalsLayout")
                    .id(SettingsID.vitalsLayout)
                layoutPicker("Ringdetails", selection: $ringLayout, id: "settings.general.ringLayout")
                    .id(SettingsID.ringLayout)
            } header: {
                Text("Ansicht").formaLabelStyle()
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle(SettingsSection.general.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func layoutPicker(_ title: String, selection: Binding<MeasurementTileLayout>, id: String) -> some View {
        Picker(title, selection: selection) {
            ForEach(MeasurementTileLayout.allCases) { Text($0.title).tag($0) }
        }
        .accessibilityIdentifier(id)
        .frame(minHeight: 44)
    }
}

// MARK: Datenschutz & Daten

struct SettingsPrivacyPage: View {
    var focus: String?
    @AppStorage(CoachProviders.consentKey) private var coachConsent = false
    @AppStorage(CoachProviders.photoConsentKey) private var coachPhotoConsent = false
    @AppStorage(FoodSettings.photoConsentKey) private var foodPhotoConsent = false

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Section {
                    if coachConsent || coachPhotoConsent || foodPhotoConsent {
                        // Nur Widerruf: Zustimmen geschieht dort, wo der Text erklärt, was gesendet wird (Coach-Dialog, Essensfoto).
                        // Der Chat-Widerruf läuft über `CoachProviders`: Er beendet auch laufende Anfragen und nimmt beide Foto-Freigaben mit.
                        if coachConsent {
                            revokeRow("Fragen an den Online-Coach", systemImage: "cloud", id: "profile.consent.chat",
                                      note: "Danach geht nichts mehr online, auch keine Fotos. Der Coach antwortet auf dem iPhone.") {
                                CoachProviders.revokeChatConsent()
                            }
                            .id(SettingsID.consentChat)
                        }
                        if coachPhotoConsent {
                            revokeRow("Fotos im Chat", systemImage: "photo", id: "profile.consent.chatPhotos",
                                      note: "Fotos im Chat werden nicht mehr gesendet. Fragen ohne Foto gehen weiter online.") {
                                coachPhotoConsent = false
                            }
                            .id(SettingsID.consentChatPhotos)
                        }
                        if foodPhotoConsent {
                            revokeRow("Fotos beim Essen", systemImage: "fork.knife", id: "profile.consent.foodPhotos",
                                      note: "Essensfotos werden nicht mehr zur Analyse gesendet. Der Chat bleibt online.") {
                                CoachProviders.revokeFoodPhotoConsent()
                            }
                            .id(SettingsID.consentFoodPhotos)
                        }
                    } else {
                        Text("Keine Freigaben aktiv")
                            .foregroundStyle(Theme.textSecondary)
                            .frame(minHeight: 44, alignment: .leading)
                            .accessibilityIdentifier("settings.privacy.none")
                    }
                } header: {
                    Text("Freigaben").formaLabelStyle()
                }
                .listRowBackground(Theme.card)
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .center) }
            }
        }
        .formaScreen()
        .navigationTitle(SettingsSection.privacy.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func revokeRow(_ title: String, systemImage: String, id: String, note: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s2) {
                SettingsRow(title: title, systemImage: systemImage, detail: "Widerrufen")
                Text(note)
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityHint("Gibt diese Freigabe zurück")
        .accessibilityIdentifier(id)
    }
}
