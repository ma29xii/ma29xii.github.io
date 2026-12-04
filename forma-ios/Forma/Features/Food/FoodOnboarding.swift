import SwiftUI

/// Erststart im Food-Tab: Ziel setzen, erste Mahlzeit, Plan erstellen. Solange etwas davon fehlt, führt eine kurze
/// Liste mit einem Knopf je Schritt hin; sobald alles da ist, verschwindet sie.
enum FoodOnboarding {
    enum Kind: String, CaseIterable, Sendable { case goal, meal, plan }

    struct Step: Identifiable, Equatable, Sendable {
        let kind: Kind
        let done: Bool
        var id: String { kind.rawValue }

        var title: String {
            switch kind {
            case .goal: "Ziel setzen"
            case .meal: "Erste Mahlzeit eintragen"
            case .plan: "Plan erstellen"
            }
        }

        var button: String {
            switch kind {
            case .goal: "Ziel festlegen"
            case .meal: "Mahlzeit eintragen"
            case .plan: "Plan erstellen"
            }
        }
    }

    nonisolated static func steps(hasGoal: Bool, hasMeal: Bool, hasPlan: Bool) -> [Step] {
        [Step(kind: .goal, done: hasGoal), Step(kind: .meal, done: hasMeal), Step(kind: .plan, done: hasPlan)]
    }

    /// Der Erststart läuft, solange mindestens ein Schritt offen ist.
    nonisolated static func isActive(_ steps: [Step]) -> Bool { steps.contains { !$0.done } }

    /// Der erste offene Schritt; ihn zeigt die Liste mit Knopf.
    nonisolated static func current(_ steps: [Step]) -> Kind? { steps.first { !$0.done }?.kind }
}

/// Drei Zeilen ohne Kasten; nur der aktuelle Schritt trägt den Knopf.
struct FoodOnboardingView: View {
    let steps: [FoodOnboarding.Step]
    let open: (FoodOnboarding.Kind) -> Void

    var body: some View {
        let current = FoodOnboarding.current(steps)
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("So startest du").formaLabelStyle()
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                HStack(spacing: Space.s3) {
                    Image(systemName: step.done ? "checkmark.circle.fill" : "\(index + 1).circle")
                        .font(.title3)
                        .foregroundStyle(step.done ? Theme.accent : Theme.textTertiary)
                        .accessibilityHidden(true)
                    Text(step.title)
                        .font(.formaRowTitle)
                        .foregroundStyle(step.done ? Theme.textTertiary : Theme.textPrimary)
                        .strikethrough(step.done)
                    Spacer(minLength: Space.s2)
                    if step.kind == current {
                        Button(step.button) { open(step.kind) }
                            .buttonStyle(.glassProminent)
                            .controlSize(.small)
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("food.onboarding." + step.kind.rawValue)
                    }
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .contain)
                .accessibilityValue(step.done ? "Erledigt" : (step.kind == current ? "Als Nächstes" : "Offen"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("food.onboarding")
    }
}
