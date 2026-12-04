import SwiftUI
import PhotosUI
import UserNotifications
import UIKit

/// Startseite der Einstellungen: Foto und Name, Suche und eine Zeile je Bereich mit Vorschau rechts.
/// Die Bereiche wohnen auf eigenen Seiten (`SettingsPages`, `SettingsAppearance`); die Suche läuft über `SettingsIndex`.
struct ProfileView: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @AppStorage("forma.birthYear") private var birthYear = 0
    @AppStorage("forma.sex") private var sexRaw = BiologicalSex.unknown.rawValue
    @AppStorage("forma.bodyWeightKg") private var weightKg = 0.0
    @AppStorage(CoachProviders.consentKey) private var coachConsent = false
    @AppStorage(CoachProviders.photoConsentKey) private var coachPhotoConsent = false
    @AppStorage(FoodSettings.photoConsentKey) private var foodPhotoConsent = false
    @AppStorage(ThemeStore.key) private var themeRaw = AppTheme.standard.rawValue
    @AppStorage(Calendar.weekStartKey) private var weekStart = Calendar.defaultWeekStart
    @AppStorage(CoachNotifier.morningKey) private var morningReport = true
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoError: String?
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var query = ""
    @State private var path: [SettingsDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                photoSection

                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section {
                        // Button statt NavigationLink: die Liste zeichnet sonst automatisch einen Pfeil.
                        Button { path.append(.body) } label: {
                            SettingsRow(title: "Body", systemImage: "figure.stand")
                        }
                        .accessibilityIdentifier("Body")
                        Button { path.append(.achievements) } label: {
                            SettingsRow(title: "Erfolge", systemImage: "seal")
                        }
                        .accessibilityIdentifier("profile.achievements")
                    }
                    .listRowBackground(Theme.card)

                    Section {
                        ForEach(SettingsSection.allCases) { section in
                            Button { path.append(.page(section, focus: nil)) } label: {
                                SettingsRow(title: section.title, systemImage: section.systemImage,
                                            detail: preview(section), dot: section == .appearance ? Theme.accent : nil)
                            }
                            .accessibilityIdentifier("settings.section.\(section.rawValue)")
                        }
                    }
                    .listRowBackground(Theme.card)

                    Section {
                    } footer: {
                        Text("Health \(ProfileText.version)")
                            .font(.formaCaption)
                            .foregroundStyle(Theme.textTertiary)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    searchResults
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
            .navigationDestination(for: SettingsDestination.self) { destination in
                destinationView(destination)
            }
            .formaScreen()
            .refreshable { await hub.syncAndNotify(background: false) }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .task { notificationStatus = await CoachNotifier.authorizationStatus() }
            // Direkt zu einer Seite (z. B. „Konto verbinden“ aus dem Coach): einmal übernehmen und verbrauchen.
            .onAppear {
                if let target = app.profileDestination { path = [target]; app.profileDestination = nil }
            }
            .task(id: selectedPhoto) {
                guard let photo = selectedPhoto else { return }
                photoError = nil
                do {
                    guard let data = try await photo.loadTransferable(type: Data.self) else {
                        throw ProfilePhotoStore.PhotoError.invalidImage
                    }
                    try Task.checkCancellation()
                    guard selectedPhoto == photo else { return }
                    app.profilePhoto = try ProfilePhotoStore.save(data)
                } catch is CancellationError {
                    return
                } catch {
                    guard !Task.isCancelled, selectedPhoto == photo else { return }
                    photoError = "Das Profilbild konnte nicht geladen werden."
                }
            }
        }
    }

    // MARK: Suche und Ziele

    @ViewBuilder private var searchResults: some View {
        let results = SettingsIndex.search(query)
        Section {
            if results.isEmpty {
                Text("Keine Treffer")
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44, alignment: .leading)
            }
            ForEach(results) { entry in
                Button { path.append(.page(entry.section, focus: entry.id)) } label: {
                    SettingsRow(title: entry.title, systemImage: entry.section.systemImage, detail: entry.section.title)
                }
                .accessibilityIdentifier("settings.result.\(entry.id)")
            }
        }
        .listRowBackground(Theme.card)
    }

    @ViewBuilder private func destinationView(_ destination: SettingsDestination) -> some View {
        switch destination {
        case .body:
            BodyProfileView()
        case .achievements:
            AchievementsView(healthScope: hub.achievementHealthScope, isSample: hub.isSample)
        case .page(let section, let focus):
            switch section {
            case .appearance: SettingsAppearancePage(focus: focus)
            case .sources: SettingsSourcesPage(focus: focus)
            case .notifications: SettingsNotificationsPage(focus: focus)
            case .coach: SettingsCoachPage(focus: focus)
            case .food: SettingsFoodPage(focus: focus)
            case .training: SettingsTrainingPage(focus: focus)
            case .general: SettingsGeneralPage(focus: focus)
            case .privacy: SettingsPrivacyPage(focus: focus)
            }
        }
    }

    /// Kurzwert rechts in der Zeile.
    private func preview(_ section: SettingsSection) -> String? {
        switch section {
        case .appearance: AppTheme.resolve(themeRaw).title
        case .sources: ProfileText.sourceSummary(hub.google)
        case .notifications: ProfileText.notifications(notificationStatus)
        case .coach: morningReport ? "Morgens an" : "Aus"
        case .food, .training: nil
        case .general: weekStart == 1 ? "Sonntag" : "Montag"
        case .privacy: ProfileText.consentSummary(count: [coachConsent, coachPhotoConsent, foodPhotoConsent].filter { $0 }.count)
        }
    }

    private var bodySummary: String? {
        ProfileText.bodySummary(birthYear: birthYear, sex: BiologicalSex(rawValue: sexRaw) ?? .unknown,
                                weightKg: weightKg, unit: app.weightUnit)
    }

    // MARK: Profilbild

    /// Kopf wie die Apple-ID-Zeile in den iOS-Einstellungen: Bild links, Name und Angaben rechts.
    private var photoSection: some View {
        Section {
            HStack(spacing: Space.s4) {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    ProfileAvatar(image: app.profilePhoto, size: 60)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.onSelection)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(Theme.selection))
                                .overlay(Circle().strokeBorder(Theme.card, lineWidth: 2))
                        }
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if app.profilePhoto != nil {
                        Button("Bild entfernen", systemImage: "trash", role: .destructive) { removePhoto() }
                    }
                }
                .accessibilityLabel(app.profilePhoto == nil ? "Profilbild wählen" : "Profilbild ändern")
                .accessibilityActions {
                    if app.profilePhoto != nil {
                        Button("Bild entfernen") { removePhoto() }
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mein Profil").font(.system(.title3, weight: .semibold))
                    if let bodySummary {
                        Text(bodySummary).font(.formaBody).foregroundStyle(Theme.textSecondary)
                    }
                    if let photoError {
                        Text(photoError).font(.formaCaption).foregroundStyle(Theme.warning)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, Space.s1)
        }
        .listRowBackground(Theme.card)
    }

    private func removePhoto() {
        selectedPhoto = nil
        do {
            try ProfilePhotoStore.remove()
            app.profilePhoto = nil
            photoError = nil
        } catch {
            photoError = "Das Profilbild konnte nicht entfernt werden."
        }
    }
}

/// Status der Google-Verbindung in Worten (testbar ohne Oberfläche).
struct GoogleStatus: Equatable {
    enum Tone: Equatable {
        case off, busy, good, problem
        var color: Color {
            switch self {
            case .off: Theme.textQuaternary
            case .busy: Theme.warning
            case .good: Theme.recoveryHigh
            case .problem: Theme.warning
            }
        }
    }

    let title: String
    var detail: String? = nil
    let tone: Tone
    var isBusy: Bool { tone == .busy }

    init(_ connection: GoogleConnection, now: Date = .now, refreshing: Bool = false) {
        switch connection {
        case .notConfigured:
            title = "Vorschau-Version"
            tone = .off
        case .disconnected:
            title = "Nicht verbunden"
            tone = .off
        case .connecting:
            title = "Verbinde …"
            tone = .busy
        case .connected(let lastSync):
            title = refreshing ? "Rufe Messwerte ab …"
                : lastSync.map { "Verbunden · \(ProfileText.stamp($0, now: now))" } ?? "Verbunden"
            tone = refreshing ? .busy : .good
        case .failed(let message):
            title = "Verbindung unterbrochen"
            detail = message
            tone = .problem
        }
    }
}

/// Kurztexte für die Einstellungen (testbar ohne Oberfläche).
enum ProfileText {
    static var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }

    static func bodySummary(birthYear: Int, sex: BiologicalSex, weightKg: Double, unit: WeightUnit) -> String? {
        var parts: [String] = []
        if birthYear > 0 { parts.append(String(birthYear)) }
        if sex != .unknown { parts.append(sex.title) }
        if weightKg.isFinite, weightKg > 0 { parts.append("\(Format.weight(weightKg, unit: unit)) \(unit.rawValue)") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// „heute, 08:15“, „gestern, 22:40“ oder „17.11., 08:15“.
    /// Zeile zur Hintergrund-Aktualisierung: geplanter Zeitpunkt oder Fehler samt Uhrzeit der Anfrage.
    /// `nil`, solange noch nie ein Termin angefragt wurde.
    static func backgroundPlan(planned: Date?, error: String?, attempt: Date?, now: Date = .now) -> (text: String, isProblem: Bool)? {
        if let error, !error.isEmpty {
            let when = attempt.map { " (\(stamp($0, now: now)))" } ?? ""
            return ("Hintergrund-Abruf nicht geplant\(when): \(error)", true)
        }
        guard let planned else { return nil }
        return ("Nächster Hintergrund-Abruf frühestens \(stamp(planned, now: now))", false)
    }

    static func stamp(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.forma
        let day: String
        if calendar.isDate(date, inSameDayAs: now) {
            day = "heute"
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  calendar.isDate(date, inSameDayAs: yesterday) {
            day = "gestern"
        } else {
            day = Format.shortDate(date)
        }
        return "\(day), \(Format.clock(date))"
    }

    /// Kurzwert der Zeile „Datenquellen“.
    static func sourceSummary(_ connection: GoogleConnection) -> String {
        switch connection {
        case .connected: "Verbunden"
        case .connecting: "Verbinde …"
        case .failed: "Unterbrochen"
        case .disconnected: "Nicht verbunden"
        case .notConfigured: "Vorschau"
        }
    }

    /// Kurzwert der Zeile „Datenschutz & Daten“.
    static func consentSummary(count: Int) -> String {
        count == 0 ? "Keine Freigaben" : count == 1 ? "1 Freigabe" : "\(count) Freigaben"
    }

    static func notifications(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .authorized, .provisional, .ephemeral: "An"
        case .denied: "Aus"
        default: "Nicht gefragt"
        }
    }
}


private struct BodyProfileView: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app
    @AppStorage("forma.birthYear") private var birthYear = 0
    @AppStorage("forma.sex") private var sexRaw = BiologicalSex.unknown.rawValue
    @AppStorage("forma.bodyWeightKg") private var weightKg = 0.0
    @State private var weightText = ""
    @State private var weightError = false
    @AppStorage(FoodGoal.heightKey) private var heightCm = 0.0
    @State private var heightText = ""
    @State private var heightError = false

    var body: some View {
        @Bindable var app = app
        Form {
            if hub.isSample {
                Section {
                    SampleDataBadge()
                    if let birthday = hub.person.birthDate {
                        LabeledContent("Geburtsjahr", value: String(Calendar.forma.component(.year, from: birthday)))
                    }
                    LabeledContent("Geschlecht", value: hub.person.sex.title)
                    LabeledContent("Gewicht", value: "\(Format.weight(SampleData.weightKg, unit: app.weightUnit)) \(app.weightUnit.rawValue)")
                }
                .listRowBackground(Theme.card)
            } else {
                Section {
                    Picker("Geburtsjahr", selection: $birthYear) {
                        Text("Nicht angegeben").tag(0)
                        let latestYear = Calendar.forma.component(.year, from: .now)
                        ForEach((1901...latestYear).reversed(), id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }
                    Picker("Geschlecht", selection: $sexRaw) {
                        ForEach(BiologicalSex.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    HStack {
                        Text("Gewicht")
                        TextField("Nicht angegeben", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Gewicht")
                        Text(app.weightUnit.rawValue).foregroundStyle(Theme.textSecondary)
                    }
                    if weightText != displayWeight(weightKg, unit: app.weightUnit) {
                        Button("Gewicht speichern") { saveWeight() }
                    }
                    if weightError {
                        Text("Gib ein Gewicht zwischen 1 und 500 kg ein oder lass das Feld leer.")
                            .font(.formaCaption).foregroundStyle(Theme.warning)
                    }
                    HStack {
                        Text("Größe")
                        TextField("Nicht angegeben", text: $heightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Körpergröße")
                        Text("cm").foregroundStyle(Theme.textSecondary)
                    }
                    if heightText != heightDisplay {
                        Button("Größe speichern") { saveHeight() }
                    }
                    if heightError {
                        Text("Gib 80 bis 250 cm ein oder lass das Feld leer.")
                            .font(.formaCaption).foregroundStyle(Theme.warning)
                    }
                } header: {
                    Text("Über dich").formaLabelStyle()
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Picker("Gewicht", selection: $app.weightUnit) {
                    Text("Kilogramm").tag(WeightUnit.kg)
                    Text("Pfund").tag(WeightUnit.lb)
                }
            } header: {
                Text("Einheiten").formaLabelStyle()
            }
            .listRowBackground(Theme.card)
        }
        .formaScreen()
        .navigationTitle("Body")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            weightText = displayWeight(weightKg, unit: app.weightUnit)
            heightText = heightDisplay
        }
        .onChange(of: birthYear) { _, _ in hub.profileChanged() }
        .onChange(of: sexRaw) { _, _ in hub.profileChanged() }
        .onChange(of: app.weightUnit) { old, new in
            let wasEdited = weightText != displayWeight(weightKg, unit: old)
            if !wasEdited {
                weightText = displayWeight(weightKg, unit: new)
            } else if let kg = inputWeight(unit: old) {
                weightText = displayWeight(kg, unit: new)
            }
            weightError = false
        }
    }

    private func displayWeight(_ kg: Double, unit: WeightUnit) -> String {
        guard kg.isFinite, kg > 0 else { return "" }
        let value = unit == .kg ? kg : kg * 2.20462
        return value.formatted(.number.grouping(.never).precision(.fractionLength(0...1)).locale(.german))
    }

    private func inputWeight(unit: WeightUnit) -> Double? {
        let value = weightText.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return 0 }
        let decimal = value.contains(",")
            ? value.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            : value
        guard let number = Double(decimal), number.isFinite else { return nil }
        return unit == .kg ? number : number / 2.20462
    }

    private var heightDisplay: String { FoodGoal.heightRange.contains(heightCm) ? FoodText.input(heightCm) : "" }

    private func saveHeight() {
        if heightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            heightCm = 0
        } else if let cm = FoodText.decimal(heightText), FoodGoal.heightRange.contains(cm) {
            heightCm = cm
        } else {
            heightError = true
            return
        }
        heightText = heightDisplay
        heightError = false
    }

    private func saveWeight() {
        guard let kg = inputWeight(unit: app.weightUnit),
              weightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (1...500).contains(kg) else {
            weightError = true
            return
        }
        weightKg = kg
        weightText = displayWeight(kg, unit: app.weightUnit)
        weightError = false
    }
}
