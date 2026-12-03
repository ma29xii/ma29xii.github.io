import Foundation

/// Apple-Health-Werte ohne HealthKit-Entitlement: Ein täglicher Kurzbefehl („Health-Beispiele finden“) schickt Zeilen
/// `Typ;Start;Ende;Wert` an Forma. Der Parser macht daraus Tageswerte; wiederholte Läufe zählen nichts doppelt.
///
/// Zeilen (Trenner `;` oder Tab, Datum ISO 8601 oder `2026-12-03 07:15`, Dezimalkomma erlaubt):
/// - `Schritte;Start;Ende;4210`, `Aktive Energie;…;Wert`
/// - `Ruhepuls;…;Wert`, `HRV;…;Wert`, `Atemfrequenz;…;Wert`, `Sauerstoff;…;Wert`
/// - `Gewicht;…;Wert` (kg)
/// - `Schlaf;Start;Ende;Phase` (Kern, Tief, REM, Wach, leer = geschlafen; „Im Bett“ wird ignoriert)
/// - `Training;Start;Ende;Name;kcal`
enum HealthImport {
    struct Report: Equatable, Sendable {
        var accepted = 0
        var rejected = 0
        var series: Set<String> = []
        var isEmpty: Bool { accepted == 0 }
    }

    struct Parsed: Sendable {
        var days: [DayMetrics] = []
        var weights: [StoredWeight] = []
        var report = Report()
    }

    struct StoredWeight: Equatable, Sendable, Codable {
        var date: Date
        var kg: Double
    }

    private enum Kind { case steps, energy, restingHR, hrv, respiratory, spo2, weight, sleep, workout }

    private static func kind(_ raw: String) -> Kind? {
        let key = raw.lowercased().filter { !" _-.".contains($0) }
        switch key {
        case "schritte", "steps", "stepcount": return .steps
        case "aktiveenergie", "activeenergy", "activeenergyburned", "aktiveenergieverbrannt": return .energy
        case "ruhepuls", "ruheherzfrequenz", "restingheartrate", "restingheartrate(bpm)": return .restingHR
        case "hrv", "herzfrequenzvariabilität", "herzfrequenzvariabilitaet", "heartratevariability",
             "heartratevariabilitysdnn": return .hrv
        case "atemfrequenz", "respiratoryrate": return .respiratory
        case "sauerstoff", "sauerstoffsättigung", "sauerstoffsaettigung", "oxygensaturation", "spo2": return .spo2
        case "gewicht", "körpergewicht", "koerpergewicht", "weight", "bodymass", "bodyweight": return .weight
        case "schlaf", "sleep", "sleepanalysis", "schlafanalyse": return .sleep
        case "training", "workout", "workouts", "trainings": return .workout
        default: return nil
        }
    }

    private static func stage(_ raw: String) -> SleepNight.Stage? {
        let key = raw.lowercased().filter { !" _-.".contains($0) }
        switch key {
        case "inbed", "imbett": return nil
        case "core", "kern", "asleepcore": return .core
        case "deep", "tief", "asleepdeep": return .deep
        case "rem", "asleeprem": return .rem
        case "awake", "wach": return .awake
        default: return .unspecified
        }
    }

    /// `wholeNumber`: Summen wie Schritte sind ganze Zahlen; „4.210“ ist dann 4210 und nicht 4,21.
    static func number(_ raw: String, wholeNumber: Bool = false) -> Double? {
        let allowed = raw.filter { "0123456789,.-".contains($0) }
        guard !allowed.isEmpty else { return nil }
        // „1.234,5“ (deutsch) und „1,234.5“ (englisch): das letzte Trennzeichen ist das Dezimalzeichen.
        var text = allowed
        if let comma = text.lastIndex(of: ","), let dot = text.lastIndex(of: ".") {
            text = comma > dot ? text.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                               : text.replacingOccurrences(of: ",", with: "")
        } else if wholeNumber, text.filter({ $0 == "," || $0 == "." }).count >= 1,
                  text.components(separatedBy: CharacterSet(charactersIn: ",.")).filter({ !$0.isEmpty }).dropFirst().allSatisfy({ $0.count == 3 }) {
            text = text.filter { $0 != "," && $0 != "." }
        } else {
            text = text.replacingOccurrences(of: ",", with: ".")
        }
        guard let value = Double(text), value.isFinite else { return nil }
        return value
    }

    static func date(_ raw: String, calendar: Calendar) -> Date? {
        let text = raw.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "dd.MM.yyyy HH:mm:ss",
                       "dd.MM.yyyy HH:mm", "yyyy-MM-dd", "dd.MM.yyyy"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    private struct Accumulator {
        var steps = 0.0, energy = 0.0
        var hasSteps = false, hasEnergy = false
        var restingHR: [Double] = [], hrv: [Double] = [], respiratory: [Double] = [], spo2: [Double] = []
        var segments: [SleepNight.Segment] = []
        var workouts: [WorkoutSummary] = []
    }

    /// Obergrenzen gegen Missbrauch und Ausreißer: Zeilenzahl, Zeitfenster der Werte und feste Wertebereiche je Reihe.
    static let lineLimit = 20_000
    static let ranges: [String: ClosedRange<Double>] = [
        "restingHR": 25...220, "hrv": 1...400, "respiratory": 4...40, "spo2": 50...100, "weight": 20...400
    ]

    static func parse(_ text: String, calendar: Calendar, now: Date = .now) -> Parsed {
        var result = Parsed()
        var perDay: [Date: Accumulator] = [:]
        var weights: [Date: (date: Date, kg: Double)] = [:]
        var seen: Set<String> = []
        let window = now.addingTimeInterval(-400 * 86_400)...now.addingTimeInterval(2 * 86_400)
        let lines = text.split(whereSeparator: \.isNewline)
        result.report.rejected += max(0, lines.count - lineLimit)

        for rawLine in lines.prefix(lineLimit) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            // Doppelte Zeilen (überlappende Zeiträume des Kurzbefehls) zählen einmal.
            guard seen.insert(line.lowercased()).inserted else { continue }
            let fields = line.split(omittingEmptySubsequences: false, whereSeparator: { $0 == ";" || $0 == "\t" })
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 3, let kind = kind(fields[0]),
                  let start = date(fields[1], calendar: calendar), window.contains(start) else {
                result.report.rejected += 1
                continue
            }
            let end = date(fields[2], calendar: calendar) ?? start
            let value = fields.count > 3 ? fields[3] : ""
            var accepted = true

            switch kind {
            case .steps, .energy:
                if let amount = number(value, wholeNumber: kind == .steps), amount >= 0 {
                    let day = calendar.startOfDay(for: start)
                    if kind == .steps { perDay[day, default: .init()].steps += amount; perDay[day, default: .init()].hasSteps = true }
                    else { perDay[day, default: .init()].energy += amount; perDay[day, default: .init()].hasEnergy = true }
                } else { accepted = false }
            case .restingHR, .hrv, .respiratory, .spo2:
                if var amount = number(value) {
                    if kind == .spo2, amount <= 1 { amount *= 100 }
                    let key = kind == .restingHR ? "restingHR" : kind == .hrv ? "hrv" : kind == .respiratory ? "respiratory" : "spo2"
                    guard ranges[key]?.contains(amount) == true else {
                        result.report.rejected += 1
                        continue
                    }
                    let day = calendar.startOfDay(for: start)
                    switch kind {
                    case .restingHR: perDay[day, default: .init()].restingHR.append(amount)
                    case .hrv: perDay[day, default: .init()].hrv.append(amount)
                    case .respiratory: perDay[day, default: .init()].respiratory.append(amount)
                    default: perDay[day, default: .init()].spo2.append(amount)
                    }
                } else { accepted = false }
            case .weight:
                if let kg = number(value), ranges["weight"]?.contains(kg) == true {
                    let day = calendar.startOfDay(for: start)
                    if weights[day].map({ $0.date <= start }) ?? true { weights[day] = (start, kg) }
                } else { accepted = false }
            case .sleep:
                if let phase = stage(value), end > start, end.timeIntervalSince(start) <= 24 * 3600 {
                    // Eine Nacht gehört zum Tag, an dem sie endet (Abendschlaf vor Mitternacht zählt zum nächsten Tag).
                    let day = calendar.startOfDay(for: end.addingTimeInterval(6 * 3600))
                    perDay[day, default: .init()].segments.append(.init(stage: phase, start: start, end: end))
                } else if stage(value) != nil { accepted = false } else { continue }
            case .workout:
                let minutes = end.timeIntervalSince(start)
                if minutes > 0 {
                    let name = value.isEmpty ? "Training" : value
                    let energy = fields.count > 4 ? number(fields[4]) : nil
                    perDay[calendar.startOfDay(for: start), default: .init()].workouts.append(
                        WorkoutSummary(name: name, start: start, duration: minutes, energy: energy))
                } else { accepted = false }
            }
            if accepted {
                result.report.accepted += 1
                result.report.series.insert(String(describing: kind))
            } else {
                result.report.rejected += 1
            }
        }

        func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }
        for (day, acc) in perDay {
            var metrics = DayMetrics(date: day)
            metrics.steps = acc.hasSteps ? acc.steps : nil
            metrics.activeEnergy = acc.hasEnergy ? acc.energy : nil
            metrics.restingHR = mean(acc.restingHR)
            metrics.hrv = mean(acc.hrv)
            metrics.respiratoryRate = mean(acc.respiratory)
            metrics.spo2 = mean(acc.spo2)
            metrics.workouts = acc.workouts
            if let first = acc.segments.map(\.start).min(), let last = acc.segments.map(\.end).max() {
                metrics.sleep = SleepNight(start: first, end: last, segments: acc.segments).resolvingStages()
            }
            // Unplausibles (zum Beispiel 0 Schritte aus einem Tippfehler oder Phantomwerte) fällt hier heraus.
            result.days.append(metrics.sanitized())
        }
        result.days.sort { $0.date < $1.date }
        result.weights = weights.values.map { StoredWeight(date: $0.date, kg: $0.kg) }.sorted { $0.date < $1.date }
        return result
    }

    /// Neue Werte über den Bestand legen. Summen (Schritte, Energie) behalten den größeren Wert, weil ein späterer Lauf
    /// mit kürzerem Zeitraum sonst einen vollen Tag mit einem Teilwert überschriebe. Mittelwerte und Schlaf ersetzt der
    /// neue Lauf; Training zählt je Einheit einmal.
    static func merge(_ existing: [DayMetrics], _ new: [DayMetrics]) -> [DayMetrics] {
        var byDate = Dictionary(existing.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
        for add in new {
            guard var day = byDate[add.date] else {
                byDate[add.date] = add
                continue
            }
            day.steps = [day.steps, add.steps].compactMap { $0 }.max()
            day.activeEnergy = [day.activeEnergy, add.activeEnergy].compactMap { $0 }.max()
            day.restingHR = add.restingHR ?? day.restingHR
            day.hrv = add.hrv ?? day.hrv
            day.respiratoryRate = add.respiratoryRate ?? day.respiratoryRate
            day.spo2 = add.spo2 ?? day.spo2
            if let night = add.sleep, night.asleep >= (day.sleep?.asleep ?? 0) { day.sleep = night }
            var workouts = day.workouts
            for workout in add.workouts where !workouts.contains(where: { workout.isSameSession(as: $0) }) {
                workouts.append(workout)
            }
            day.workouts = workouts.sorted { $0.start < $1.start }
            byDate[add.date] = day
        }
        return byDate.values.sorted { $0.date < $1.date }
    }
}

/// Der übernommene Bestand: eine kleine JSON-Datei in Application Support, die letzten 120 Tage.
struct HealthImportStore: Sendable {
    struct Stored: Equatable, Sendable, Codable {
        var days: [DayMetrics] = []
        var weights: [HealthImport.StoredWeight] = []
        var lastImport: Date?
        var lastCount = 0
    }

    let url: URL?
    static let keepDays = 120

    /// Die Version steckt im Dateinamen: ein neues Format bekommt `-v2` und liest den alten Bestand nicht fehlerhaft ein.
    static let standard = HealthImportStore(
        url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("health-import-v1.json"))

    /// Kurzbefehl und App lesen und schreiben dieselbe Datei; das Sperren macht „lesen, verbinden, schreiben“ unteilbar.
    private static let lock = NSLock()

    func load() -> Stored {
        guard let url, let data = try? Data(contentsOf: url) else { return Stored() }
        guard let decoded = try? JSONDecoder().decode(Stored.self, from: data) else {
            // Unlesbar: zur Seite legen, damit das nächste Speichern sie nicht still überschreibt.
            let aside = url.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return Stored()
        }
        return decoded
    }

    @discardableResult
    func save(_ stored: Stored) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(stored) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    struct Outcome: Equatable, Sendable {
        var report: HealthImport.Report
        var saved: Bool
        var stored: Stored
    }

    /// Text parsen, mit dem Bestand verbinden, speichern. Ohne erkannte Zeile wird nichts gespeichert.
    func importText(_ text: String, calendar: Calendar, now: Date) -> Outcome {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        let parsed = HealthImport.parse(String(text.prefix(4_000_000)), calendar: calendar, now: now)
        let current = load()
        guard !parsed.report.isEmpty else { return Outcome(report: parsed.report, saved: false, stored: current) }
        var next = current
        let cutoff = calendar.startOfDay(for: now).adding(days: -Self.keepDays)
        next.days = HealthImport.merge(current.days, parsed.days).filter { $0.date >= cutoff }
        var weights = Dictionary(current.weights.map { (calendar.startOfDay(for: $0.date), $0) }, uniquingKeysWith: { _, last in last })
        for weight in parsed.weights { weights[calendar.startOfDay(for: weight.date)] = weight }
        next.weights = weights.values.filter { $0.date >= cutoff }.sorted { $0.date < $1.date }
        next.lastImport = now
        next.lastCount = parsed.report.accepted
        return Outcome(report: parsed.report, saved: save(next), stored: next)
    }
}

/// Fehler des Kurzbefehls: erscheinen im Kurzbefehl selbst, damit ein stummes „nichts passiert“ ausbleibt.
enum HealthImportError: LocalizedError {
    case nothingRecognized, notSaved

    var errorDescription: String? {
        switch self {
        case .nothingRecognized:
            "Forma hat keine Zeile erkannt. Jede Zeile braucht Typ;Start;Ende;Wert, zum Beispiel Schritte;2026-12-03T08:00:00+01:00;2026-12-03T09:00:00+01:00;1200."
        case .notSaved:
            "Die Werte konnten nicht gespeichert werden."
        }
    }
}

extension Notification.Name {
    /// Der Kurzbefehl hat Werte übernommen; ein laufender DataHub lädt den Bestand neu.
    static let formaHealthImported = Notification.Name("forma.health.imported")
}
