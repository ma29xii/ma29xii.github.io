import Foundation

/// Die Seiten der Einstellungen unter der Startseite.
enum SettingsSection: String, CaseIterable, Hashable, Identifiable, Sendable {
    case appearance, sources, notifications, coach, food, training, general, privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: "Darstellung"
        case .sources: "Datenquellen"
        case .notifications: "Mitteilungen"
        case .coach: "Coach"
        case .food: "Food & Ziele"
        case .training: "Training & Schlaf"
        case .general: "Allgemein"
        case .privacy: "Datenschutz & Daten"
        }
    }

    var systemImage: String {
        switch self {
        case .appearance: "paintpalette"
        case .sources: "heart.text.square"
        case .notifications: "bell"
        case .coach: "bubble.left.and.bubble.right"
        case .food: "fork.knife"
        case .training: "figure.strengthtraining.traditional"
        case .general: "gearshape"
        case .privacy: "hand.raised"
        }
    }
}

/// Ziel in der Navigation der Einstellungen. `focus` ist die Zeile, zu der die Seite scrollt.
enum SettingsDestination: Hashable, Sendable {
    case page(SettingsSection, focus: String?)
    case body
    case achievements
}

/// Kennungen der Zeilen: Seite und Suchverzeichnis benutzen dieselben Werte.
enum SettingsID {
    static let design = "appearance.design"
    static let colors = "appearance.colors"
    static let background = "appearance.background"
    static let reset = "appearance.reset"
    static let foodGoals = "food.goals"
    static let sleepPlan = "training.sleepPlan"
    static let google = "sources.google"
    static let refresh = "sources.refresh"
    static let backgroundRefresh = "sources.backgroundRefresh"
    static let permission = "notifications.permission"
    static let morning = "notifications.morning"
    static let bedtime = "notifications.bedtime"
    static let values = "notifications.values"
    static let weekStart = "general.weekStart"
    static let consentChat = "privacy.consentChat"
    static let consentChatPhotos = "privacy.consentChatPhotos"
    static let consentFoodPhotos = "privacy.consentFoodPhotos"
    static let captions = "coach.captions"
    static let meals = "food.meals"
    static let fasting = "food.fasting"
    static let todayFocus = "general.todayFocus"
    static let vitalsLayout = "general.vitalsLayout"
    static let ringLayout = "general.ringLayout"
    static let lastUpdate = "sources.lastUpdate"
    static let dayMode = "general.dayMode"
    static let hevy = "coach.hevy"
}

struct SettingsEntry: Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let section: SettingsSection
    var keywords: [String] = []
}

/// Statisches Zeilenverzeichnis für die Suche. Neue Einstellung = neue Zeile hier (der Test prüft Seiten und Kennungen).
enum SettingsIndex {
    static let entries: [SettingsEntry] = [
        .init(id: SettingsID.design, title: "Design", section: .appearance,
              keywords: ["Thema", "Theme", "Hintergrund", "Schein", "Klassisch", "Verlauf"]),
        .init(id: SettingsID.colors, title: "Farben", section: .appearance,
              keywords: ["Akzent", "Strain", "Recovery", "Sleep", "Ampel", "Farbe"]),
        .init(id: SettingsID.background, title: "Hintergrund", section: .appearance,
              keywords: ["Sternenhimmel", "Sterne", "Schein"]),
        .init(id: SettingsID.reset, title: "Zurücksetzen", section: .appearance, keywords: ["Standard"]),
        .init(id: SettingsID.foodGoals, title: "Ziele", section: .food,
              keywords: ["Kalorien", "Makros", "Protein", "Kohlenhydrate", "Fett", "Essen"]),
        .init(id: SettingsID.sleepPlan, title: "Schlafplan", section: .training,
              keywords: ["Bettzeit", "Weckzeit", "Schlafbedarf", "Schlaf"]),
        .init(id: SettingsID.google, title: "Google Health", section: .sources,
              keywords: ["Verbinden", "Trennen", "Konto", "Datenquelle"]),
        .init(id: SettingsID.refresh, title: "Jetzt aktualisieren", section: .sources, keywords: ["Abruf", "Sync"]),
        .init(id: SettingsID.backgroundRefresh, title: "Hintergrundaktualisierung", section: .sources,
              keywords: ["Abruf", "Hintergrund"]),
        .init(id: SettingsID.permission, title: "Mitteilungen", section: .notifications,
              keywords: ["Erlauben", "Benachrichtigungen"]),
        .init(id: SettingsID.morning, title: "Coach am Morgen", section: .coach, keywords: ["Briefing", "Mitteilung"]),
        .init(id: SettingsID.bedtime, title: "Bettzeit-Erinnerung", section: .notifications,
              keywords: ["Schlaf", "Schlafenszeit"]),
        .init(id: SettingsID.values, title: "Werte in der Mitteilung", section: .coach, keywords: ["Zahlen"]),
        .init(id: SettingsID.weekStart, title: "Wochenstart", section: .general,
              keywords: ["Montag", "Sonntag", "Woche"]),
        .init(id: SettingsID.consentChat, title: "Fragen an den Online-Coach", section: .privacy,
              keywords: ["Widerrufen", "Freigabe", "Chat"]),
        .init(id: SettingsID.consentChatPhotos, title: "Fotos im Chat", section: .privacy,
              keywords: ["Widerrufen", "Freigabe", "Bild"]),
        .init(id: SettingsID.consentFoodPhotos, title: "Fotos beim Essen", section: .privacy,
              keywords: ["Widerrufen", "Freigabe", "Bild"]),
        .init(id: SettingsID.captions, title: "Untertitel im Anruf", section: .coach,
              keywords: ["Sprachanruf", "Transkript", "Text"]),
        .init(id: SettingsID.meals, title: "Mahlzeiten pro Tag", section: .food,
              keywords: ["OMAD", "One Meal a Day", "Essen"]),
        .init(id: SettingsID.fasting, title: "Fastenfenster", section: .food,
              keywords: ["Fasten", "Stunden", "16:8"]),
        .init(id: SettingsID.todayFocus, title: "Heute: nur das Nächste", section: .general,
              keywords: ["Fokus", "Kacheln", "Today"]),
        .init(id: SettingsID.vitalsLayout, title: "Gesundheitswerte", section: .general,
              keywords: ["Ansicht", "Karten", "Balken", "Kacheln"]),
        .init(id: SettingsID.ringLayout, title: "Ringdetails", section: .general,
              keywords: ["Ansicht", "Karten", "Balken", "Kacheln"]),
        .init(id: SettingsID.dayMode, title: "Modus", section: .general,
              keywords: ["Aktiv", "Urlaub", "Krank", "Pause"]),
        .init(id: SettingsID.lastUpdate, title: "Zuletzt aktualisiert", section: .sources,
              keywords: ["Abruf", "Sync", "Stand"]),
        .init(id: SettingsID.hevy, title: "Hevy", section: .coach,
              keywords: ["Verbinden", "Import", "Training", "Krafttraining", "Schlüssel"])
    ]

    static func entries(in section: SettingsSection) -> [SettingsEntry] {
        entries.filter { $0.section == section }
    }

    /// Alle Suchwörter müssen in Titel, Seite oder Stichwörtern vorkommen; Groß-/Kleinschreibung und Umlaute egal.
    static func search(_ query: String) -> [SettingsEntry] {
        let words = fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        return entries.filter { entry in
            let haystack = fold(([entry.title, entry.section.title] + entry.keywords).joined(separator: " "))
            return words.allSatisfy { haystack.contains($0) }
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }
}
