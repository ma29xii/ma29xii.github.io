import Foundation

/// F29: Stress-Spitze erkennen, um eine Atemübung vorzuschlagen. Wellness-Hinweis, keine Diagnose.
/// Die Stufe „hoch“ (`StressZone.high`, Wert ab 2 von 3) stammt aus der abgeleiteten Stress-Schätzung der App.
/// Eine Spitze ist ein zusammenhängender Block hoher Werte von mindestens 30 Minuten, der gerade erst endet. Einzelne Ausreißer
/// zählen nicht, weil HRV-Schätzungen kurzfristig stark schwanken.
/// Hintergrund: Langsame, tiefe Atmung (etwa 6 Atemzüge pro Minute) erhöht kurzfristig die HRV und senkt die empfundene Anspannung;
/// Übersicht in Zaccaro et al. 2018, Front Hum Neurosci 12:353.
enum StressSpike {
    /// Mindestdauer des Blocks hoher Werte.
    static let minimumDuration: TimeInterval = 30 * 60
    /// Größte Lücke zwischen zwei Slots, die noch als zusammenhängend gilt.
    static let maximumGap: TimeInterval = 5 * 60
    /// Der Block muss höchstens so lange vor `now` geendet haben, sonst ist die Spitze vorbei.
    static let freshness: TimeInterval = 45 * 60
    /// Mindestabstand zur letzten Mitteilung.
    static let cooldown: TimeInterval = 60 * 60

    static func detect(slots: [StressSlot], now: Date, lastNotified: Date?) -> Bool {
        if let lastNotified, now.timeIntervalSince(lastNotified) < cooldown { return false }
        let measured = slots.filter { slot in
            guard let value = slot.value, value.isFinite, slot.end > slot.start, slot.end <= now else { return false }
            return true
        }.sorted { $0.start < $1.start }
        guard let last = measured.last, now.timeIntervalSince(last.end) <= freshness,
              StressZone(value: last.value ?? 0) == .high else { return false }
        // Rückwärts den zusammenhängenden Block hoher Werte ab dem letzten Slot messen.
        var duration = last.end.timeIntervalSince(last.start)
        var previousStart = last.start
        for slot in measured.dropLast().reversed() {
            guard previousStart.timeIntervalSince(slot.end) <= maximumGap,
                  StressZone(value: slot.value ?? 0) == .high else { break }
            duration += slot.end.timeIntervalSince(slot.start)
            previousStart = slot.start
        }
        return duration >= minimumDuration
    }
}
