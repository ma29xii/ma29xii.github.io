import SwiftData
import SwiftUI

/// Rückfragen bei unklaren Bitten, damit der Coach nichts rät.
enum CoachClarify {
    private static let verbs = ["trag", "trage", "speicher", "speichere", "log", "logge", "buch", "buche", "füg", "füge", "speichern", "eintragen", "loggen"]
    private static let fillers: Set<String> = ["das", "es", "ein", "mal", "bitte", "das ein", "mir", "doch", "hinzu", "dazu", "ab"]

    /// Eine Rückfrage, wenn die Bitte ein Eintragen meint, aber nicht sagt, was. Sonst `nil`.
    static func question(for text: String) -> String? {
        let words = text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        guard let first = words.first, verbs.contains(first), words.count <= 4,
              words.dropFirst().allSatisfy({ fillers.contains($0) }) else { return nil }
        return "Was soll ich eintragen? Zum Beispiel „Wasser 500“, „Gewicht 82,4“ oder „2 Eier und Toast“."
    }
}

/// „Lösch meinen letzten Eintrag“: nur eigene Logs von heute, und erst nach Bestätigung auf der Karte.
enum CoachDelete {
    enum Target: String, Sendable {
        case food, water, weight
        var label: String { self == .food ? "Essen" : self == .water ? "Wasser" : "Gewicht" }
    }

    /// `isDelete` heißt: die Nachricht will einen Eintrag löschen. Ohne klares `target` fragt der Coach zurück.
    static func request(_ text: String) -> (isDelete: Bool, target: Target?) {
        let q = text.lowercased()
        guard q.contains("lösch") || q.contains("loesch") || q.contains("entfern") || q.contains("rückgängig") else {
            return (false, nil)
        }
        guard q.contains("letzte") || q.contains("zuletzt") || q.contains("eintrag") || q.contains("rückgängig") else {
            return (false, nil)
        }
        if q.contains("wasser") || q.contains("getrunken") { return (true, .water) }
        if q.contains("gewicht") || q.contains("wiegen") { return (true, .weight) }
        if q.contains("essen") || q.contains("mahlzeit") || q.contains("gegessen") || q.contains("kalorien") { return (true, .food) }
        return (true, nil)
    }

    static let clarification = "Was soll ich löschen: das letzte Essen, Wasser oder Gewicht von heute?"
}

/// Zeigt den letzten Eintrag von heute und löscht ihn erst auf Tipp.
struct CoachDeleteCard: View {
    let target: CoachDelete.Target
    let onDone: (String) -> Void

    @Environment(\.modelContext) private var context
    @Query private var foods: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var weights: [FoodWeightEntry]

    init(target: CoachDelete.Target, onDone: @escaping (String) -> Void, now: Date = .now) {
        self.target = target
        self.onDone = onDone
        let start = Calendar.forma.startOfDay(for: now)
        var food = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.date >= start }, sortBy: [SortDescriptor(\.date, order: .reverse)])
        food.fetchLimit = 1
        var water = FetchDescriptor<FoodWaterEntry>(predicate: #Predicate { $0.date >= start }, sortBy: [SortDescriptor(\.date, order: .reverse)])
        water.fetchLimit = 1
        var weight = FetchDescriptor<FoodWeightEntry>(predicate: #Predicate { $0.date >= start }, sortBy: [SortDescriptor(\.date, order: .reverse)])
        weight.fetchLimit = 1
        _foods = Query(food)
        _waters = Query(water)
        _weights = Query(weight)
    }

    private var summary: String? {
        switch target {
        case .food: foods.first.map { "\($0.name)\($0.energy.map { ", \(Format.number($0)) kcal" } ?? "")" }
        case .water: waters.first.map { "\(Format.number($0.milliliters)) ml Wasser" }
        case .weight: weights.first.map { "\(Format.number($0.kilograms, decimals: 1)) kg" }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            if let summary {
                Text("Letzten Eintrag löschen?").font(.headline)
                Text(summary).foregroundStyle(Theme.textSecondary)
                HStack {
                    Button("Löschen", role: .destructive) { delete(summary) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("coach.delete.confirm")
                    Button("Behalten") { onDone("Okay, ich lasse alles, wie es ist.") }
                        .accessibilityIdentifier("coach.delete.cancel")
                }
                .frame(minHeight: 44)
            } else {
                Text("Heute gibt es keinen Eintrag zu \(target.label), den ich löschen könnte.").foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.s4)
        .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.plate))
        .accessibilityIdentifier("coach.delete")
    }

    private func delete(_ summary: String) {
        switch target {
        case .food: if let item = foods.first { context.delete(item) }
        case .water: if let item = waters.first { context.delete(item) }
        case .weight: if let item = weights.first { context.delete(item) }
        }
        do {
            try context.save()
            onDone("Gelöscht: \(summary).")
        } catch {
            onDone("Das Löschen hat nicht geklappt. Der Eintrag bleibt.")
        }
    }
}

/// Wie viel der Coach auf Today kommentiert. Today liest `CoachQuiet.level`.
enum CoachQuiet {
    static let key = "forma.coach.todayComments"

    enum Level: String, CaseIterable, Identifiable, Sendable {
        case normal, few, off
        var id: String { rawValue }
        var title: String { self == .normal ? "Normal" : self == .few ? "Wenig" : "Aus" }
    }

    static func level(in store: UserDefaults = .standard) -> Level {
        Level(rawValue: store.string(forKey: key) ?? "") ?? .normal
    }

    /// Ob ein Kommentar der Wichtigkeit `priority` (0 = Hinweis, 1 = wichtig) gezeigt wird.
    static func shows(priority: Int, _ level: Level) -> Bool {
        switch level {
        case .normal: true
        case .few: priority >= 1
        case .off: false
        }
    }
}
