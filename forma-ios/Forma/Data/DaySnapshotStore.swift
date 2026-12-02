import Foundation

/// Eingefrorene Scores eines abgeschlossenen Tages. So bleibt die Rückschau stabil, auch wenn sich
/// die Basislinien später ändern oder der Verlauf neu geladen wird.
struct DaySnapshot: Codable, Equatable, Sendable {
    var sleepScore: Int?
    var recovery: Int?
    var strain: Int?
}

/// Eine kleine JSON-Datei in Application Support, ein Eintrag je Tag („2026-12-01“). Schreibt atomar.
struct DaySnapshotStore: Sendable {
    let url: URL?

    static let standard = DaySnapshotStore(
        url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("day-snapshots.json"))

    /// Fehlt die Datei, ist das normal. Ist sie unlesbar, wandert sie als `.corrupt` zur Seite (sonst überschriebe das
    /// nächste Speichern sie still) und `issue` sagt es.
    func load() -> (snapshots: [String: DaySnapshot], issue: String?) {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return ([:], nil) }
        do {
            let data = try Data(contentsOf: url)
            return (try JSONDecoder().decode([String: DaySnapshot].self, from: data), nil)
        } catch {
            let aside = url.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return ([:], "Die gespeicherten Tagesbilder waren unlesbar und wurden zur Seite gelegt.")
        }
    }

    @discardableResult
    func save(_ snapshots: [String: DaySnapshot]) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(snapshots) else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func key(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Ergänzt Snapshots für alle abgeschlossenen Tage mit Daten, die noch keinen haben. Bestehende bleiben unverändert.
    static func freezing(_ existing: [String: DaySnapshot], days: [DayMetrics], today: Date,
                         calendar: Calendar) -> [String: DaySnapshot] {
        var result = existing
        for day in days where day.date < today && SyncStore.hasData(day) {
            let id = Self.key(day.date, calendar: calendar)
            guard result[id] == nil else { continue }
            let scores = DashboardDay(day: day, history: days)
            result[id] = DaySnapshot(sleepScore: scores.sleepScore, recovery: scores.recovery, strain: scores.strain)
        }
        return result
    }
}
