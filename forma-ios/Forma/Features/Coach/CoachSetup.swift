import SwiftUI

/// Was dem Coach beim ersten Start fehlt und was der nächste Schritt ist. Rein und testbar.
/// Der Coach antwortet auch ohne beides lokal, sagt aber ehrlich, was er damit nicht kann.
enum CoachSetup {
    enum Step: Equatable, Sendable { case ready, key, data, keyAndData }

    static func step(hasKey: Bool, isSample: Bool, hasData: Bool) -> Step {
        if isSample { return .ready }
        switch (hasKey, hasData) {
        case (true, true): return .ready
        case (false, true): return .key
        case (true, false): return .data
        case (false, false): return .keyAndData
        }
    }

    /// Eine Zeile unter lokalen Antworten, mit dem einen nächsten Schritt. Leer, wenn nichts fehlt.
    static func hint(_ step: Step) -> String? {
        switch step {
        case .ready: nil
        case .key: "Das war meine lokale Antwort. Für ausführliche Antworten trägst du einen Coach-Schlüssel ein (Einstellungen › Coach)."
        case .data: "Ich habe noch keine Gesundheitsdaten von dir. Verbinde ein Konto, dann antworte ich mit deinen Werten."
        case .keyAndData: "Ich habe noch keine Daten und keinen Coach-Schlüssel. Erster Schritt: Konto verbinden, danach den Schlüssel eintragen."
        }
    }

    static func title(_ step: Step) -> String {
        switch step {
        case .ready: ""
        case .key: "Online-Coach einrichten"
        case .data: "Noch keine Daten"
        case .keyAndData: "Coach einrichten"
        }
    }

    static func detail(_ step: Step) -> String {
        switch step {
        case .ready: ""
        case .key: "Ohne Schlüssel antworte ich nur mit einfachen Regeln auf deinem iPhone. Mit Schlüssel werden die Antworten ausführlich."
        case .data: "Ohne Schlaf-, Puls- und Trainingsdaten kann ich nichts über dich sagen. Verbinde ein Konto in den Einstellungen."
        case .keyAndData: "Ich brauche Daten, um etwas über dich zu sagen, und einen Schlüssel für ausführliche Antworten."
        }
    }
}

/// Karte auf dem leeren Coach-Bildschirm: sagt, was fehlt, und bietet genau einen Knopf je Schritt.
struct CoachSetupCard: View {
    let step: CoachSetup.Step
    let onKey: () -> Void
    let onAccount: () -> Void

    var body: some View {
        if step != .ready {
            VStack(alignment: .leading, spacing: Space.s2) {
                Text(CoachSetup.title(step)).font(.headline)
                Text(CoachSetup.detail(step)).font(.subheadline).foregroundStyle(Theme.textSecondary)
                HStack(spacing: Space.s2) {
                    if step == .data || step == .keyAndData {
                        Button("Konto verbinden", action: onAccount)
                            .buttonStyle(.glass)
                            .accessibilityIdentifier("coach.setup.account")
                    }
                    // Zwei Stile als Ternary ergeben zwei Typen und kompilieren nicht: je Fall ein eigener Knopf.
                    if step == .key {
                        Button("Schlüssel eintragen", action: onKey)
                            .buttonStyle(.glassProminent)
                            .accessibilityIdentifier("coach.setup.key")
                    } else if step == .keyAndData {
                        Button("Schlüssel eintragen", action: onKey)
                            .buttonStyle(.glass)
                            .accessibilityIdentifier("coach.setup.key")
                    }
                }
                .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.s4)
            .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.plate))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("coach.setup")
        }
    }
}
