import Foundation

/// Vitamine und Mineralstoffe, die Food zusätzlich zu den Hauptwerten summiert.
/// Werte stehen in `unit` (nicht in Gramm wie bei Open Food Facts).
enum FoodMicro: String, CaseIterable, Identifiable, Codable, Sendable {
    case vitaminA, vitaminC, vitaminD, vitaminB12, folate, iron, calcium, magnesium, potassium, zinc, omega3

    var id: Self { self }

    var title: String {
        switch self {
        case .vitaminA: "Vitamin A"
        case .vitaminC: "Vitamin C"
        case .vitaminD: "Vitamin D"
        case .vitaminB12: "Vitamin B12"
        case .folate: "Folat"
        case .iron: "Eisen"
        case .calcium: "Calcium"
        case .magnesium: "Magnesium"
        case .potassium: "Kalium"
        case .zinc: "Zink"
        case .omega3: "Omega-3"
        }
    }

    var unit: String {
        switch self {
        case .vitaminA, .vitaminD, .vitaminB12, .folate: "µg"
        case .omega3: "g"
        default: "mg"
        }
    }

    /// Feldname bei Open Food Facts (dort in Gramm je 100 g).
    var offKey: String {
        switch self {
        case .vitaminA: "vitamin-a"
        case .vitaminC: "vitamin-c"
        case .vitaminD: "vitamin-d"
        case .vitaminB12: "vitamin-b12"
        case .folate: "vitamin-b9"
        case .iron: "iron"
        case .calcium: "calcium"
        case .magnesium: "magnesium"
        case .potassium: "potassium"
        case .zinc: "zinc"
        case .omega3: "omega-3-fat"
        }
    }

    /// Faktor von Gramm auf `unit`.
    var fromGrams: Double {
        switch unit {
        case "µg": 1_000_000
        case "mg": 1_000
        default: 1
        }
    }

    /// Richtwert für Erwachsene pro Tag, gerundet aus DGE-Referenzwerten (Mittel über Geschlecht und Altersgruppen);
    /// Omega-3 nach EFSA/DGE-Orientierung. Kein individueller Bedarf.
    var dailyTarget: Double {
        switch self {
        case .vitaminA: 900
        case .vitaminC: 100
        case .vitaminD: 20
        case .vitaminB12: 4
        case .folate: 300
        case .iron: 12
        case .calcium: 1_000
        case .magnesium: 350
        case .potassium: 4_000
        case .zinc: 10
        case .omega3: 1.5
        }
    }

    /// Liest die Mikronährstoffe aus dem `nutriments`-Objekt von Open Food Facts. Fehlende Werte bleiben weg.
    static func values(fromNutriments fields: [String: Any], suffix: String) -> [String: Double]? {
        var result: [String: Double] = [:]
        for micro in allCases {
            let raw = fields[micro.offKey + suffix]
            let grams: Double?
            if let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                grams = number.doubleValue
            } else if let text = raw as? String {
                grams = Double(text.replacingOccurrences(of: ",", with: "."))
            } else {
                grams = nil
            }
            // Mehr als 100 g je 100 g ist ein Datenfehler.
            if let grams, grams.isFinite, (0...1).contains(grams) { result[micro.rawValue] = grams * micro.fromGrams }
        }
        return result.isEmpty ? nil : result
    }

    /// Tagessumme je Nährstoff; nur Einträge mit Angabe zählen.
    static func total(of entries: [FoodEntry]) -> [FoodMicro: Double] {
        var sums: [FoodMicro: Double] = [:]
        for entry in entries {
            for (key, value) in entry.micros {
                if let micro = FoodMicro(rawValue: key) { sums[micro, default: 0] += value }
            }
        }
        return sums
    }
}
