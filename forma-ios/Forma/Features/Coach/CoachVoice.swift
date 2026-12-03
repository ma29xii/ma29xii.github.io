import AVFoundation

/// Wählt die Stimme des Coachs. Feste Reihenfolge unter den deutschen Männerstimmen: Premium, dann Erweitert, dann die
/// beste normale; Spaßstimmen (Grandpa, Rocko, Eddy …) sind nie dabei. Gibt es keine deutsche Männerstimme, spricht die
/// Systemstimme für Deutsch, und die Einstellungen sagen das ehrlich (`upgradeHint`). Eine Stimme in `forma.coach.voice`
/// (Kennung) hat Vorrang. Die Rangfolge ist rein und testbar; `best()` füttert sie mit den installierten Stimmen.
enum CoachVoice {
    static let overrideKey = "forma.coach.voice"

    struct Candidate: Equatable, Sendable {
        var identifier: String
        var name: String
        var language: String
        /// 0 Standard, 1 Enhanced, 2 Premium.
        var quality: Int
        /// Männlich laut System. Viele Stimmen melden nichts; dann zählt der Name.
        var isMale: Bool
    }

    /// Deutsche Männerstimmen, die Apple als normale Stimmen ausliefert. Nur ein Hinweis, wenn das System das Geschlecht nicht meldet.
    nonisolated static let maleNames: Set<String> = ["markus", "martin", "yannick", "viktor"]

    /// Neuheits- und Spaßstimmen. Sie sind nie die Stimme des Coachs, auch nicht als Notlösung.
    nonisolated static let noveltyNames: Set<String> = [
        "grandpa", "grandma", "rocko", "eddy", "flo", "reed", "sandy", "shelley", "superstar", "bubbles", "bahh", "boing",
        "bells", "cellos", "jester", "organ", "trinoids", "whisper", "wobble", "zarvox", "albert", "fred", "junior", "kathy",
        "ralph", "deranged", "hysterical", "princess", "agnes", "bad", "good"
    ]

    nonisolated private static func firstName(_ name: String) -> String {
        name.lowercased().split(whereSeparator: { $0 == " " || $0 == "(" }).first.map(String.init) ?? ""
    }

    nonisolated static func looksMale(_ name: String) -> Bool { maleNames.contains(firstName(name)) }
    nonisolated static func isNovelty(_ name: String) -> Bool { noveltyNames.contains(firstName(name)) }

    /// Beste deutsche Männerstimme: Premium vor Erweitert vor Standard, bei Gleichstand de-DE zuerst. `nil`, wenn es keine gibt.
    nonisolated static func pick(from candidates: [Candidate], preferred: String? = nil) -> Candidate? {
        if let preferred, let chosen = candidates.first(where: { $0.identifier == preferred }) { return chosen }
        let men = candidates.filter {
            $0.language.lowercased().hasPrefix("de") && !isNovelty($0.name) && ($0.isMale || looksMale($0.name))
        }
        func score(_ c: Candidate) -> Int { c.quality * 10 + (c.language == "de-DE" ? 5 : 0) }
        // `max` nimmt bei Gleichstand die letzte; die erste Stimme der Liste soll gewinnen.
        return men.reduce(nil as Candidate?) { best, next in
            guard let best else { return next }
            return score(next) > score(best) ? next : best
        }
    }

    nonisolated static func candidate(_ voice: AVSpeechSynthesisVoice) -> Candidate {
        Candidate(identifier: voice.identifier, name: voice.name, language: voice.language,
                  quality: voice.quality == .premium ? 2 : voice.quality == .enhanced ? 1 : 0,
                  isMale: voice.gender == .male)
    }

    @MainActor
    static func best(defaults: UserDefaults = .standard) -> AVSpeechSynthesisVoice? {
        let candidates = AVSpeechSynthesisVoice.speechVoices().map(candidate)
        if let chosen = pick(from: candidates, preferred: defaults.string(forKey: overrideKey)),
           let voice = AVSpeechSynthesisVoice(identifier: chosen.identifier) {
            return voice
        }
        return AVSpeechSynthesisVoice(language: "de-DE")
    }

    /// Hinweis für die Einstellungen: fehlt eine deutsche Männerstimme in hoher Qualität, sagt er ehrlich, was gerade spricht.
    nonisolated static func upgradeHint(candidates: [Candidate]) -> String? {
        guard let best = pick(from: candidates) else {
            return "Auf diesem iPhone ist keine deutsche Männerstimme geladen. Es spricht die Systemstimme. Lade unter Einstellungen › Bedienungshilfen › Gesprochene Inhalte › Stimmen › Deutsch eine männliche Stimme in Premium oder Erweitert."
        }
        if best.quality >= 1 { return nil }
        return "Die deutsche Männerstimme ist nur in Standardqualität da. Lade unter Einstellungen › Bedienungshilfen › Gesprochene Inhalte › Stimmen › Deutsch die Premium- oder Erweitert-Version."
    }
}
