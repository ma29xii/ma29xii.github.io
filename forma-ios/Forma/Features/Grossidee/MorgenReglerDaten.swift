import Foundation

/// Brücke zwischen den App-Daten (`DayMetrics`, Alkohol, Koffein) und dem Morgen-Regler.
enum MorgenReglerDaten {
    /// Gramm Alkohol je Standardgetränk.
    static let grammProDrink = 14.0
    /// Es werden höchstens so viele der jüngsten Paare gelernt.
    static let maxPaare = 90

    /// Lernpaare: Tag D (Belastung, Alkohol, Koffein) mit der Nacht danach und der Erholung am Morgen D+1.
    /// `alkoholGramm` und `spaetKoffeinTage` sind je Tagesbeginn geschlüsselt (wie bei `AlcoholEffect`).
    static func paare(historie: [DayMetrics], alkoholGramm: [Date: Double], spaetKoffeinTage: Set<Date>,
                      calendar: Calendar = .forma) -> [ReglerLernpaar] {
        let tage = historie.sorted { $0.date < $1.date }
        var out: [ReglerLernpaar] = []
        for (i, tag) in tage.enumerated() where i + 1 < tage.count {
            let morgen = tage[i + 1]
            let start = calendar.startOfDay(for: tag.date)
            guard calendar.isDate(morgen.date, inSameDayAs: start.adding(days: 1)),
                  let nacht = morgen.sleep, nacht.asleep > 3 * 3600, morgen.hrv != nil else { continue }
            let davor = Array(tage[...i])
            let score = DashboardDay.sleepScore(morgen, history: davor) ?? 0
            let erholung = Double(ScoreEngine.recovery(today: morgen, history: davor, sleepScore: score))
            let f = ReglerFaktoren(schlafStunden: nacht.asleep / 3600,
                                   belastung: Double(ScoreEngine.strain(tag)),
                                   drinks: (alkoholGramm[start] ?? 0) / grammProDrink,
                                   spaetKoffein: spaetKoffeinTage.contains(start))
            out.append(ReglerLernpaar(tag: start, faktoren: f, erholung: erholung))
        }
        return Array(out.suffix(maxPaare))
    }

    /// Startstellung der Regler für heute Abend: bisherige Belastung, eingetragener Alkohol und Koffein,
    /// Schlaf = Schnitt der letzten Nächte (sonst Bedarf, sonst 7,5 h).
    static func start(heute: DayMetrics, historie: [DayMetrics], alkoholGramm: [Date: Double],
                      spaetKoffeinTage: Set<Date>, calendar: Calendar = .forma) -> ReglerFaktoren {
        let start = calendar.startOfDay(for: heute.date)
        let letzte = historie.sorted { $0.date < $1.date }.suffix(14).compactMap { d -> Double? in
            guard let s = d.sleep?.asleep, s > 3 * 3600 else { return nil }
            return s / 3600
        }
        let schlaf = letzte.isEmpty ? 7.5 : letzte.reduce(0, +) / Double(letzte.count)
        return ReglerFaktoren(schlafStunden: (schlaf * 2).rounded() / 2,
                              belastung: Double(ScoreEngine.strain(heute)),
                              drinks: ((alkoholGramm[start] ?? 0) / grammProDrink).rounded(),
                              spaetKoffein: spaetKoffeinTage.contains(start))
    }
}

/// Alles, was der Bildschirm von außen braucht. Wer ihn einhängt, füllt das aus vorhandenen Daten.
struct MorgenReglerEingabe: Sendable {
    var heute: DayMetrics
    var historie: [DayMetrics]
    /// Gramm Alkohol je Tagesbeginn.
    var alkoholGramm: [Date: Double] = [:]
    var spaetKoffeinTage: Set<Date> = []
    /// Echte Erholung je Tagesbeginn, damit das Treffer-Konto Prognosen prüfen kann (leer = nur Anzeige).
    var echteErholung: [Date: Double] = [:]
}

/// Treffer-Konto: gespeicherte Prognosen gegen die echte Erholung am nächsten Morgen.
struct ReglerTreffer: Sendable, Equatable, Codable, Identifiable {
    /// Tag, an dem die Prognose gilt (der Morgen danach), „2026-12-04“.
    let tag: String
    var prognose: Double
    var echt: Double?
    var id: String { tag }
}

struct ReglerTrefferKonto {
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "forma.morgenregler.treffer") {
        self.defaults = defaults
        self.key = key
    }

    static func tagesschluessel(_ date: Date, calendar: Calendar = .forma) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func laden() -> [ReglerTreffer] {
        guard let data = defaults.data(forKey: key),
              let liste = try? JSONDecoder().decode([ReglerTreffer].self, from: data) else { return [] }
        return liste
    }

    /// Merkt die Prognose für den Morgen `fuer` (überschreibt eine frühere desselben Tages). Hält höchstens 60.
    func speichere(prognose: Int, fuer: Date, calendar: Calendar = .forma) {
        let tag = Self.tagesschluessel(fuer, calendar: calendar)
        var liste = laden().filter { $0.tag != tag }
        liste.append(ReglerTreffer(tag: tag, prognose: Double(prognose), echt: nil))
        liste.sort { $0.tag < $1.tag }
        schreibe(Array(liste.suffix(60)))
    }

    /// Trägt echte Werte (Tagesbeginn → Erholung) in offene Einträge ein und gibt den neuen Stand zurück.
    @discardableResult
    func gleicheAb(echt: [Date: Double], calendar: Calendar = .forma) -> [ReglerTreffer] {
        let nachTag = Dictionary(echt.map { (Self.tagesschluessel($0.key, calendar: calendar), $0.value) },
                                 uniquingKeysWith: { _, neu in neu })
        var liste = laden()
        for i in liste.indices where liste[i].echt == nil {
            if let wert = nachTag[liste[i].tag], wert.isFinite { liste[i].echt = wert }
        }
        schreibe(liste)
        return liste
    }

    private func schreibe(_ liste: [ReglerTreffer]) {
        if let data = try? JSONEncoder().encode(liste) { defaults.set(data, forKey: key) }
    }

    /// Mittlere absolute Abweichung der letzten `n` geprüften Prognosen; `nil` unter 3 Prüfungen.
    static func mittlereAbweichung(_ liste: [ReglerTreffer], letzte n: Int = 14) -> (punkte: Double, anzahl: Int)? {
        let geprueft = liste.filter { $0.echt != nil }.sorted { $0.tag < $1.tag }.suffix(n)
        guard geprueft.count >= 3 else { return nil }
        let summe = geprueft.reduce(0.0) { $0 + abs($1.prognose - ($1.echt ?? $1.prognose)) }
        return (summe / Double(geprueft.count), geprueft.count)
    }
}
