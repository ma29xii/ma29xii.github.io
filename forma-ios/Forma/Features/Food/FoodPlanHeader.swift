import SwiftUI

/// Oben im Food-Tab: was heute auf dem Plan steht, dazu Essensplan und Einkauf. Kalorien sind nur Nebensache.
struct FoodPlanHeader: View {
    let plannedNames: [String]
    /// z. B. „Trainingstag: Beine“; `nil` an freien Tagen.
    var trainingTitle: String?
    let open: (FoodHomeRoute) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            VStack(alignment: .leading, spacing: Space.s2) {
                Text("Heute auf dem Plan").formaLabelStyle()
                if plannedNames.isEmpty {
                    Text("Noch nichts geplant")
                        .font(.formaTitle)
                        .foregroundStyle(Theme.textPrimary)
                } else {
                    ForEach(Array(plannedNames.prefix(4).enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.formaRowTitle)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    }
                    if plannedNames.count > 4 {
                        Text("und \(plannedNames.count - 4) weitere")
                            .font(.formaCaption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("food.planHeader")

            if let trainingTitle {
                Label(trainingTitle, systemImage: "dumbbell")
                    .font(.formaBody)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("food.trainingDay")
            }

            let actions = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Space.s3)) : AnyLayout(HStackLayout(spacing: Space.s3))
            actions {
                action("calendar", plannedNames.isEmpty ? "Plan erstellen" : "Essensplan", route: .plan, id: "food.planHeader.plan")
                action("cart", "Einkauf", route: .shopping, id: "food.planHeader.shopping")
            }
            // Immer Essensplan und Trainingsplan: die Karte kommt vom Training.
            TrainingPlanCard()
        }
    }

    private func action(_ symbol: String, _ title: String, route: FoodHomeRoute, id: String) -> some View {
        Button { open(route) } label: {
            Label(title, systemImage: symbol).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.glass)
        .accessibilityIdentifier(id)
    }
}

/// Kalorien und Eiweiß in einer ruhigen Zeile statt der großen Ringe. Tippen öffnet die Ziele.
struct FoodDayBrief: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let energy: FoodSum
    let target: Double
    let protein: FoodSum
    let proteinGoal: Double

    var body: some View {
        let left = energy.remaining(of: target)
        let over = (left ?? 0) < 0
        let kcal = left.map { FoodText.number(abs($0)) + (over ? " kcal zu viel" : " kcal übrig") }
            ?? "\(FoodText.number(energy.known)) kcal erfasst"
        // Eiweiß führt, die Kalorien sind eine kleine Nebenzahl.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s1)) : AnyLayout(HStackLayout(spacing: Space.s3))
        layout {
            Text("Eiweiß \(FoodDayHero.text(protein, shown: protein.known)) / \(FoodText.number(proteinGoal)) g")
                .font(.formaValue)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Space.s2)
            Text(kcal)
                .font(.formaCaption)
                .foregroundStyle(over ? Theme.older : Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heute")
        .accessibilityValue("\(kcal), Eiweiß \(FoodText.number(protein.known)) von \(FoodText.number(proteinGoal)) Gramm")
    }
}
