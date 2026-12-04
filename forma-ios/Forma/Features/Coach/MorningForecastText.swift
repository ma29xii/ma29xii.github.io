import Foundation

/// Die lokale Coach-Antwort auf „Wie erholt wache ich morgen auf?“. Ehrlich: Eine Zahl gibt es nur aus eigenen Daten
/// (mindestens 7 Tage mit Schlaf und Erholung), und sie heißt Schätzung. Sonst sagt der Coach, was noch fehlt.
enum MorningForecastText {
    /// Ab so vielen Lernpaaren (Tag plus Nacht danach plus Erholung) rechnet der Coach eine Prognose.
    static let minimumPairs = 7

    static func isRequest(_ question: String) -> Bool {
        // „Guten Morgen“ und „heute morgen“ meinen nicht den kommenden Morgen.
        let q = question.lowercased().replacingOccurrences(of: "guten morgen", with: "")
            .replacingOccurrences(of: "heute morgen", with: "")
        guard q.contains("morgen") else { return false }
        return ["erholt", "erholung", "aufwach", "prognose", "so wird morgen", "morgen planen"].contains { q.contains($0) }
    }

    nonisolated static func pairCount(days: [DayMetrics]) -> Int {
        MorgenReglerDaten.paare(historie: days, alkoholGramm: [:], spaetKoffeinTage: []).count
    }

    static func answer(_ c: CoachEngine.Context) -> String {
        guard !c.isSample else { return "Mit Beispieldaten gibt es keine Prognose für morgen." }
        let days = c.history + [c.today]
        if let line = CoachMemory.tomorrowLine(days: days) {
            return line + "\n\nGenauer wird es im Morgen-Regler: Dort stellst du Schlaf, Belastung, Alkohol und Koffein ein. Du findest ihn im Plus unter „Morgen planen“."
        }
        let have = pairCount(days: days)
        return "Dafür habe ich noch zu wenig Daten. Eine Schätzung rechne ich erst ab \(minimumPairs) Tagen mit Schlaf und Erholung, bei dir sind es \(have). Bis dahin gilt: früher ins Bett und weniger Belastung am Abend helfen meistens. Das ist ein Richtwert, keine Prognose."
    }
}
