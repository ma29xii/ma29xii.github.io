import Foundation

/// Brücke zwischen den App-Daten (`DayMetrics`, Alkohol, Koffein) und dem Morgen-Regler.
enum MorgenReglerDaten {
    /// Gramm Alkohol je Standardgetränk.
    static let grammProDrink = 14.0
    /// Es werden höchstens so viele der jüngsten Paare gelernt.
    static let maxPaare = 90
    /// Ab dieser Uhrzeit gilt die Belastung des Tages als weitgehend gelaufen (Kachel mit Zahl, Prognose automatisch gemerkt).
    static let abendStunde = 17
    static let merkStunde = 21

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
            // Ehrlich benannt: Zielgröße ist der angezeigte Erholungswert, und der enthält den Schlafwert selbst.
            // Der Schlaf-Zusammenhang ist deshalb teils die Formel (Zirkelschluss); die Oberfläche sagt „Prognose deines Erholungswerts“.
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
                      spaetKoffeinTage: Set<Date>, calendar: Calendar = .forma, jetzt: Date = .now) -> ReglerFaktoren {
        let start = calendar.startOfDay(for: heute.date)
        // Das Modell lernt mit der Belastung des ganzen Tages. Vor dem Abend ist die bisherige Belastung zu klein
        // und die Prognose fiele zu gut aus: dann gilt der übliche Tageswert (Median der letzten 14 Tage), falls höher.
        let bisher = Double(ScoreEngine.strain(heute))
        let ganzeTage = historie.filter { $0.date < start }.sorted { $0.date < $1.date }.suffix(14).map { Double(ScoreEngine.strain($0)) }.sorted()
        let typisch = ganzeTage.count >= 5 ? ganzeTage[ganzeTage.count / 2] : nil
        let belastung = calendar.component(.hour, from: jetzt) < abendStunde ? max(bisher, typisch ?? bisher) : bisher
        let letzte = historie.sorted { $0.date < $1.date }.suffix(14).compactMap { d -> Double? in
            guard let s = d.sleep?.asleep, s > 3 * 3600 else { return nil }
            return s / 3600
        }
        let schlaf = letzte.isEmpty ? 7.5 : letzte.reduce(0, +) / Double(letzte.count)
        return ReglerFaktoren(schlafStunden: (schlaf * 2).rounded() / 2,
                              belastung: belastung,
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
    /// Prognose der verschobenen Regler („Plan“). Zählt nicht fürs Konto: Hält sich Maxi nicht daran, ist das nicht der Fehler des Modells.
    var plan: Double?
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
        let alt = laden().first { $0.tag == tag }
        var liste = laden().filter { $0.tag != tag }
        liste.append(ReglerTreffer(tag: tag, prognose: Double(prognose), echt: nil, plan: alt?.plan))
        liste.sort { $0.tag < $1.tag }
        schreibe(Array(liste.suffix(60)))
    }

    /// Merkt den Plan (verschobene Regler) separat. Gibt es für den Tag noch keine Prognose aus echten Werten,
    /// legt der Eintrag sie mit `prognose` an (die Prognose aus den echten Werten, nie der Plan).
    func merkePlan(_ plan: Int, prognose: Int, fuer: Date, calendar: Calendar = .forma) {
        let tag = Self.tagesschluessel(fuer, calendar: calendar)
        var liste = laden()
        if let i = liste.firstIndex(where: { $0.tag == tag }) {
            liste[i].plan = Double(plan)
        } else {
            liste.append(ReglerTreffer(tag: tag, prognose: Double(prognose), echt: nil, plan: Double(plan)))
            liste.sort { $0.tag < $1.tag }
        }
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

// MARK: Eingabe an einer Stelle bauen

extension MorgenReglerDaten {
    /// Erholung der letzten 30 Tage je Tagesbeginn, damit das Treffer-Konto Prognosen prüfen kann.
    static func echteErholung(_ days: [DayMetrics], calendar: Calendar = .forma) -> [Date: Double] {
        let sorted = days.sorted { $0.date < $1.date }
        var result: [Date: Double] = [:]
        for index in sorted.indices.suffix(30) {
            let day = sorted[index]
            guard day.sleep != nil, day.hrv != nil else { continue }
            let history = Array(sorted[..<index])
            let score = DashboardDay.sleepScore(day, history: history) ?? 0
            result[calendar.startOfDay(for: day.date)] = Double(ScoreEngine.recovery(today: day, history: history, sleepScore: score))
        }
        return result
    }

    /// Eine Quelle für Kachel und Blatt: gleiche Daten, gleiche Zahl. `nil` ohne Tage oder mit Beispieldaten.
    static func eingabe(tage: [DayMetrics], isSample: Bool, alkoholGrammProEintrag: [(date: Date, gramm: Double)],
                        koffein: [(date: Date, milligrams: Double)], calendar: Calendar = .forma) -> MorgenReglerEingabe? {
        guard !isSample, !tage.isEmpty else { return nil }
        // „Heute“ ist der heutige Tag, auch wenn der letzte Datensatz älter ist (sonst gälte die Prognose für übermorgen).
        let today = calendar.startOfDay(for: .now)
        let heute = tage.last { calendar.startOfDay(for: $0.date) == today } ?? DayMetrics(date: today)
        let alkohol = Dictionary(grouping: alkoholGrammProEintrag) { calendar.startOfDay(for: $0.date) }
            .mapValues { $0.reduce(0) { $0 + $1.gramm } }
        return MorgenReglerEingabe(heute: heute, historie: tage, alkoholGramm: alkohol,
                                   spaetKoffeinTage: JournalEffect.lateCaffeineDays(koffein),
                                   echteErholung: echteErholung(tage, calendar: calendar))
    }
}
