import Foundation

/// Einkaufsliste zum Teilen: Gang für Gang in der Reihenfolge des Ladens, mit Kästchen zum Abhaken in jeder Notiz-App.
enum FoodShoppingShare {
    /// Leerer Text, wenn nichts mehr offen ist. Abgehakte Artikel fehlen; sie liegen schon im Korb.
    nonisolated static func text(_ lines: [ShoppingLine], date: Date = .now) -> String {
        let open = lines.filter { !$0.bought }
        guard !open.isEmpty else { return "" }
        let day = date.formatted(.dateTime.day().month(.wide).locale(.german))
        var text = "Einkauf · \(day)"
        for step in FoodShoppingSteps.steps(from: open) {
            text += "\n\n" + step.group.title
            for line in step.lines { text += "\n☐ \(line.name) – \(line.quantity.text)" }
        }
        text += "\n\n\(open.count) Artikel"
        return text
    }
}
