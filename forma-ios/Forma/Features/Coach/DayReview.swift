import Foundation

/// Der Abend-Rückblick als Coach-Antwort: nur gemessene Werte von heute, dazu eine Sache für morgen. Nichts wird geschätzt.
enum DayReview {
    static func isRequest(_ question: String) -> Bool {
        let q = question.lowercased()
        return q.contains("rückblick") || q.contains("rueckblick") || q.contains("wie war mein tag") || q.contains("wie war der tag")
    }

    static func answer(_ c: CoachEngine.Context) -> String {
        var lines: [String] = []
        if c.strainAvailable { lines.append("Belastung \(c.scores.strain)\(c.trainedToday ? ", du hast trainiert" : ", kein Training")") }
        else if c.trainedToday { lines.append("Du hast heute trainiert") }
        if let hours = c.sleepDuration { lines.append("Letzte Nacht \(Format.duration(hours)) Schlaf") }
        if c.recoveryAvailable { lines.append("Erholung heute \(c.scores.recovery)") }
        guard !lines.isEmpty else {
            return "Für heute fehlen noch Messwerte aus Google Health. Sobald sie da sind, schaue ich mit dir auf den Tag."
        }
        return "Dein Tag: " + lines.joined(separator: ". ") + ".\n" + tomorrow(c)
    }

    /// Eine Sache für morgen, aus Schlafschuld und Erholung.
    static func tomorrow(_ c: CoachEngine.Context) -> String {
        if let debt = c.sleepDebt, debt > 3600 { return "Morgen: früher ins Bett, dir fehlen \(Format.duration(debt)) Schlaf." }
        if c.recoveryAvailable, c.scores.recovery < WeekPlanner.lowRecovery { return "Morgen: lockerer Tag, die Erholung ist niedrig." }
        return "Morgen: so weitermachen wie heute."
    }
}
