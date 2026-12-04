import SwiftData
import SwiftUI

/// Reste-Verwertung: aus dem, was noch da ist, ein Gericht der eingebauten Rezeptliste vorschlagen.
enum FoodLeftovers {
    struct Suggestion: Equatable, Sendable {
        let dish: MealPlanDish
        /// Zutaten des Rezepts, die du schon hast.
        let matched: [String]
        /// Zutaten, die noch fehlen (ohne Grundvorrat wie Öl oder Butter).
        let missing: [String]
    }

    /// Das gilt als im Haus und zählt weder als vorhanden noch als fehlend.
    static let staples: Set<String> = ["olivenöl", "butter", "sojasauce", "knoblauch", "zitrone", "tomatenmark"]

    /// Zerlegt eine Eingabe an Komma, Semikolon und Zeilenumbruch; leere und doppelte Einträge fallen weg.
    nonisolated static func parse(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: { ",;\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    /// „Hähnchen“ passt auf „Hähnchenbrust“ und „Reis“ auf „Basmatireis“; sehr kurze Wörter nur bei Gleichheit.
    nonisolated static func matches(_ have: String, _ need: String) -> Bool {
        let a = have.lowercased().trimmingCharacters(in: .whitespaces)
        let b = need.lowercased().trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b { return true }
        guard a.count >= 3, b.count >= 3 else { return false }
        return a.contains(b) || b.contains(a)
    }

    /// Die besten Rezepte für die vorhandenen Zutaten: erst nach Treffern, dann nach wenigen fehlenden.
    /// Ab zwei vorhandenen Zutaten; wer nur eine einzige nennt, bekommt Rezepte mit dieser einen.
    nonisolated static func suggest(have: [String], recipes: [MealPlanDish] = MealPlanLogic.recipes,
                                    limit: Int = 3) -> [Suggestion] {
        guard !have.isEmpty else { return [] }
        let minimum = have.count == 1 ? 1 : 2
        let found = recipes.compactMap { recipe -> Suggestion? in
            var matched: [String] = []
            var missing: [String] = []
            for ingredient in recipe.ingredients {
                if staples.contains(ingredient.lowercased()) { continue }
                if have.contains(where: { matches($0, ingredient) }) { matched.append(ingredient) } else { missing.append(ingredient) }
            }
            return matched.count >= minimum ? Suggestion(dish: recipe, matched: matched, missing: missing) : nil
        }
        let ranked = found.sorted { lhs, rhs in
            if lhs.matched.count != rhs.matched.count { return lhs.matched.count > rhs.matched.count }
            if lhs.missing.count != rhs.missing.count { return lhs.missing.count < rhs.missing.count }
            return lhs.dish.name < rhs.dish.name
        }
        return Array(ranked.prefix(max(0, limit)))
    }
}

/// „Was ist noch da?“ eintippen oder aus dem Einkauf übernehmen, dann kommen Gerichte dazu.
struct FoodLeftoversView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [FoodPlanItem]
    @State private var text = ""
    @State private var added: Set<String> = []
    @State private var saveError = false

    init() {
        let from = Calendar.forma.date(byAdding: .day, value: -7, to: Calendar.forma.startOfDay(for: .now)) ?? .distantPast
        _items = Query(filter: #Predicate<FoodPlanItem> { $0.day >= from }, sort: \FoodPlanItem.createdAt)
    }

    private var boughtNames: [String] {
        FoodPlanLogic.shoppingLines(from: items.compactMap { $0.entry }, today: .now).filter(\.bought).map(\.name)
    }

    var body: some View {
        let suggestions = FoodLeftovers.suggest(have: FoodLeftovers.parse(text))
        NavigationStack {
            List {
                Section {
                    TextField("Was ist noch da?", text: $text, axis: .vertical)
                        .lineLimit(2...6)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("leftovers.input")
                    if !boughtNames.isEmpty {
                        Button("Aus dem Einkauf übernehmen") {
                            text = FoodLeftovers.parse(text + "," + boughtNames.joined(separator: ",")).joined(separator: ", ")
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("leftovers.fromShopping")
                    }
                } header: {
                    Text("Vorrat").formaLabelStyle()
                } footer: {
                    Text("Mit Komma trennen, zum Beispiel: Reis, Paprika, Hähnchen.")
                }
                .listRowBackground(Theme.card)

                if suggestions.isEmpty {
                    Section {
                        Text(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                             ? "Schreib auf, was noch da ist, dann schlage ich ein Gericht vor."
                             : "Dazu passt noch kein Gericht. Nenn mehr Zutaten.")
                            .font(.formaBody)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(minHeight: 44, alignment: .leading)
                    }
                    .listRowBackground(Theme.card)
                } else {
                    ForEach(suggestions, id: \.dish.name) { suggestion in
                        Section { card(suggestion) }
                            .listRowBackground(Theme.card)
                    }
                }
            }
            .formaScreen()
            .navigationTitle("Reste verwerten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Schließen")
                }
            }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Das Gericht konnte nicht auf den Plan. Versuch es noch einmal.")
            }
        }
    }

    private func card(_ suggestion: FoodLeftovers.Suggestion) -> some View {
        let done = added.contains(suggestion.dish.name)
        return VStack(alignment: .leading, spacing: Space.s2) {
            Text(suggestion.dish.name).font(.formaRowTitle)
            Text("Hast du: " + suggestion.matched.joined(separator: ", "))
                .font(.formaCaption)
                .foregroundStyle(Theme.textSecondary)
            if !suggestion.missing.isEmpty {
                Text("Fehlt noch: " + suggestion.missing.joined(separator: ", "))
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textTertiary)
            }
            Button { add(suggestion.dish) } label: {
                Text(done ? "Auf dem Plan" : "Heute auf den Plan").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.glass)
            .disabled(done)
            .accessibilityIdentifier("leftovers.add")
        }
        .accessibilityElement(children: .contain)
    }

    private func add(_ dish: MealPlanDish) {
        do {
            let item = try MealPlanLogic.item(for: dish, day: Calendar.forma.startOfDay(for: .now), meal: FoodMeal.current())
            try FoodEntry.saveChange(in: context) { context.insert(item) }
            added.insert(dish.name)
        } catch {
            saveError = true
        }
    }
}
