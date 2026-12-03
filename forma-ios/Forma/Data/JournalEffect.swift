import Foundation

/// Eigene Tags, die du pro Tag setzt. Koffein (spät) und Alkohol kommen aus den vorhandenen Einträgen, nicht von hier.
enum JournalTag: String, CaseIterable, Codable, Identifiable, Sendable {
    case supplements, stress, sauna

    var id: String { rawValue }
    var title: String {
        switch self {
        case .supplements: "Supplements"
        case .stress: "Stress"
        case .sauna: "Sauna"
        }
    }
    var systemImage: String {
        switch self {
        case .supplements: "pills"
        case .stress: "bolt.heart"
        case .sauna: "flame"
        }
    }
}

/// Eine kleine JSON-Datei in Application Support: Tageschlüssel („2026-12-01“) → gesetzte Tags.
struct JournalStore: Sendable {
    let url: URL?

    static let standard = JournalStore(
        url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("journal.json"))

    func load() -> [String: Set<JournalTag>] {
        guard let url, let data = try? Data(contentsOf: url) else { return [:] }
        guard let decoded = try? JSONDecoder().decode([String: Set<JournalTag>].self, from: data) else {
            // Unlesbar: zur Seite legen, damit das nächste Speichern sie nicht still überschreibt.
            let aside = url.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return [:]
        }
        return decoded
    }

    @discardableResult
    func save(_ entries: [String: Set<JournalTag>]) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(entries) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Schaltet `tag` für `day` um und liefert den neuen Stand.
    static func toggled(_ tag: JournalTag, on day: Date, in entries: [String: Set<JournalTag>],
                        calendar: Calendar = .forma) -> [String: Set<JournalTag>] {
        var result = entries
        let key = DaySnapshotStore.key(day, calendar: calendar)
        var tags = result[key] ?? []
        if tags.contains(tag) { tags.remove(tag) } else { tags.insert(tag) }
        result[key] = tags.isEmpty ? nil : tags
        return result
    }

    /// Tage (Beginn des Tages), an denen `tag` gesetzt ist.
    static func days(with tag: JournalTag, in entries: [String: Set<JournalTag>], calendar: Calendar = .forma) -> Set<Date> {
        var result: Set<Date> = []
        for (key, tags) in entries where tags.contains(tag) {
            let parts = key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { continue }
            result.insert(calendar.startOfDay(for: date))
        }
        return result
    }
}

/// Vergleich: Nächte nach einem Tag mit Tag gegen die übrigen Nächte (Ruhepuls, HRV, Schlafdauer).
/// Beobachtung, kein Beweis. Mindestzahlen (3 und 7) sind HEURISTIK, wie bei `AlcoholEffect`.
enum JournalEffect {
    struct Result: Equatable, Sendable {
        let restingHRDelta: Double?
        let hrvChange: Double?
        /// Schlafdauer in Minuten, getaggt minus übrige.
        let sleepDeltaMinutes: Double?
        let taggedNights: Int
        let otherNights: Int
    }

    static let minimumTagged = 3
    static let minimumOther = 7

    /// `taggedDays`: Beginn der Kalendertage mit Tag. Die Nacht nach Tag d steht in `days` unter d + 1.
    static func evaluate(days: [DayMetrics], taggedDays: Set<Date>, calendar: Calendar = .forma) -> Result? {
        var tagged: [DayMetrics] = [], other: [DayMetrics] = []
        for day in days {
            let before = calendar.startOfDay(for: day.date).adding(days: -1)
            guard days.contains(where: { calendar.isDate($0.date, inSameDayAs: before) }) || taggedDays.contains(before) else { continue }
            if taggedDays.contains(before) { tagged.append(day) } else { other.append(day) }
        }
        guard tagged.count >= minimumTagged, other.count >= minimumOther else { return nil }
        func mean(_ list: [DayMetrics], _ value: (DayMetrics) -> Double?) -> Double? {
            let values = list.compactMap(value).filter { $0.isFinite && $0 > 0 }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        var hr: Double?, hrv: Double?, sleep: Double?
        if let a = mean(tagged, { $0.restingHR }), let b = mean(other, { $0.restingHR }) { hr = a - b }
        if let a = mean(tagged, { $0.hrv }), let b = mean(other, { $0.hrv }) { hrv = (a - b) / b }
        if let a = mean(tagged, { $0.sleep?.asleep }), let b = mean(other, { $0.sleep?.asleep }) { sleep = (a - b) / 60 }
        guard hr != nil || hrv != nil || sleep != nil else { return nil }
        return Result(restingHRDelta: hr, hrvChange: hrv, sleepDeltaMinutes: sleep,
                      taggedNights: tagged.count, otherNights: other.count)
    }

    /// Tage mit Koffein ab 15 Uhr (Zeit lokal).
    static func lateCaffeineDays(_ entries: [(date: Date, milligrams: Double)], calendar: Calendar = .forma) -> Set<Date> {
        Set(entries.filter { calendar.component(.hour, from: $0.date) >= 15 && $0.milligrams > 0 }
            .map { calendar.startOfDay(for: $0.date) })
    }
}
