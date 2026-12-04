import SwiftUI

/// „Frag mich anders“: drei Fragen, die zur Tageszeit und zu den Daten passen. Rein lokal, ohne Schlüssel.
enum CoachSuggestions {
    struct Input: Equatable, Sendable {
        var hour: Int
        var recoveryAvailable = false
        var recovery: Int?
        var trainedToday = false
        var forecastAvailable = false
        var hasData = true
        /// Ohne Schlüssel (und ohne Beispielmodus) werden nur Fragen angeboten, die der Coach lokal beantwortet.
        var hasKey = true
    }

    /// Spiegelt die Erkennung in `CoachEngine.localAnswer`: Fragen, die dort eine echte Antwort bekommen.
    nonisolated static func isLocallyAnswerable(_ question: String) -> Bool {
        if MorningForecastText.isRequest(question) || WeekPlanText.isRequest(question) || DayReview.isRequest(question) { return true }
        let q = question.lowercased()
        return ["hrv", "erhol", "bett", "schlaf", "nacht", "train", "belast"].contains { q.contains($0) }
    }

    nonisolated static func questions(_ i: Input) -> [String] {
        let all = candidates(i)
        let pool = i.hasKey ? all : all.filter(isLocallyAnswerable)
        return Array(pool.prefix(3))
    }

    private nonisolated static func candidates(_ i: Input) -> [String] {
        guard i.hasData else {
            return ["Was kannst du für mich tun?", "Plane meine Woche", "Wann soll ich ins Bett?",
                    "Wie erhole ich mich heute besser?"]
        }
        var out: [String] = []
        switch i.hour {
        case 4..<11:
            out.append("Wie war mein Schlaf?")
            out.append(i.recoveryAvailable && (i.recovery ?? 100) < 34 ? "Wie erhole ich mich heute besser?" : "Was sollte ich heute trainieren?")
        case 11..<17:
            out.append(i.trainedToday ? "Wie war mein Training?" : "Lohnt sich heute ein Training?")
            out.append("Wie viel Eiweiß fehlt mir noch?")
        case 17..<22:
            out.append("Wie war mein Tag?")
            out.append("Wann soll ich ins Bett?")
        default:
            out.append("Wann soll ich ins Bett?")
            out.append("Warum schlafe ich schlecht?")
        }
        if i.forecastAvailable { out.append("Wie erholt wache ich morgen auf?") }
        out.append("Plane meine Woche")
        out.append("Gib mir einen Rückblick auf die Woche")
        out.append("Wann soll ich ins Bett?")
        var seen = Set<String>()
        return out.filter { seen.insert($0).inserted }
    }
}

struct CoachSuggestionChips: View {
    let questions: [String]
    let onAsk: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Frag mich anders").font(.subheadline).foregroundStyle(Theme.textSecondary)
            ForEach(questions, id: \.self) { question in
                Button(question) { onAsk(question) }
                    .buttonStyle(.glass)
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach.suggestions")
    }
}
