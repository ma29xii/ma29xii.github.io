import Foundation

/// Einkaufsmengen der eingebauten Rezepte (roh, zum Einkaufen) für eine ganze Portion.
/// Gerichte von der KI oder ohne Eintrag hier bleiben bei „für n Mahlzeiten“.
enum FoodRecipeAmounts {
    private static func g(_ value: Double) -> ShoppingQuantity { ShoppingQuantity(kind: .grams, value: value) }
    private static func ml(_ value: Double) -> ShoppingQuantity { ShoppingQuantity(kind: .milliliters, value: value) }
    private static func pc(_ value: Double) -> ShoppingQuantity { ShoppingQuantity(kind: .pieces, value: value) }

    static let table: [String: [String: ShoppingQuantity]] = [
        "Hähnchen-Reis-Bowl mit Brokkoli": ["Hähnchenbrust": g(300), "Basmatireis": g(130), "Brokkoli": g(250),
                                           "Olivenöl": ml(15), "Sojasauce": ml(20)],
        "Lachs mit Kartoffeln und Spinat": ["Lachsfilet": g(250), "Kartoffeln": g(400), "Spinat": g(200),
                                           "Zitrone": pc(1), "Butter": g(20)],
        "Rindergulasch mit Vollkornnudeln": ["Rindfleisch": g(300), "Paprika": g(200), "Zwiebeln": g(100),
                                            "Tomaten": g(200), "Vollkornnudeln": g(150)],
        "Thunfisch-Nudelsalat mit Joghurtdressing": ["Vollkornnudeln": g(130), "Thunfisch": g(200), "Mais": g(100),
                                                    "Gurke": g(150), "Joghurt": g(150)],
        "Putenpfanne mit Gemüsereis": ["Putenbrust": g(320), "Reis": g(130), "Zucchini": g(200),
                                       "Karotten": g(150), "Zwiebeln": g(80)],
        "Rotes Linsen-Curry mit Reis und Skyr": ["Rote Linsen": g(120), "Kokosmilch": ml(100), "Tomaten": g(200),
                                                "Spinat": g(150), "Reis": g(80), "Skyr": g(250)],
        "Rührei-Bowl mit Avocado und Vollkornbrot": ["Eier": pc(5), "Avocado": pc(1), "Vollkornbrot": g(100),
                                                    "Tomaten": g(150), "Hüttenkäse": g(200)],
        "Hackfleisch-Gemüse-Pfanne mit Kartoffeln": ["Rinderhack": g(350), "Kartoffeln": g(500), "Paprika": g(200),
                                                    "Zucchini": g(200), "Tomatenmark": g(20)],
        "Kabeljau mit Süßkartoffeln und Bohnen": ["Kabeljau": g(350), "Süßkartoffeln": g(400), "grüne Bohnen": g(200),
                                                 "Olivenöl": ml(15), "Zitrone": pc(1)],
        "Hähnchen-Quark-Wraps mit Salat": ["Wraps": pc(3), "Hähnchenbrust": g(250), "Magerquark": g(250),
                                          "Salat": g(100), "Gurke": g(150)],
        "Garnelen-Reispfanne mit Paprika": ["Garnelen": g(300), "Reis": g(120), "Paprika": g(200),
                                           "Erbsen": g(100), "Knoblauch": g(10)],
        "Kichererbsen-Bowl mit Feta und Ei": ["Kichererbsen": g(240), "Feta": g(100), "Eier": pc(2),
                                             "Gurke": g(150), "Quinoa": g(80)],
        "Pellkartoffeln mit Kräuterquark und Gurkensalat": ["Kartoffeln": g(500), "Magerquark": g(400), "Gurke": g(200),
                                                           "Leinöl": ml(15), "Schnittlauch": g(10)],
        "Spinat-Rührei mit Bratkartoffeln": ["Eier": pc(6), "Spinat": g(200), "Kartoffeln": g(400),
                                            "Zwiebeln": g(80), "Hüttenkäse": g(200)],
        "Quark-Pfannkuchen mit Beeren": ["Eier": pc(4), "Magerquark": g(250), "Haferflocken": g(80),
                                        "Beeren": g(150), "Skyr": g(150)],
        "Linseneintopf mit Räuchertofu": ["Tellerlinsen": g(150), "Räuchertofu": g(200), "Karotten": g(150),
                                         "Sellerie": g(100), "Kartoffeln": g(300)],
        "Putenschnitzel mit Kartoffelsalat": ["Putenschnitzel": g(320), "Kartoffeln": g(450), "Gurke": g(150),
                                             "Senf": g(15), "Joghurt": g(150)],
        "Tofu-Gemüse-Pfanne mit Edamame": ["Tofu": g(300), "Edamame": g(150), "Paprika": g(200),
                                          "Reis": g(100), "Sojasauce": ml(20)],
        "Seelachs mit Senfsauce und Kartoffelpüree": ["Seelachs": g(320), "Kartoffeln": g(450), "Senf": g(20),
                                                     "Karotten": g(150), "Milch": ml(100)],
        "Matjes mit Pellkartoffeln und Quarkdip": ["Matjes": g(250), "Kartoffeln": g(400), "Magerquark": g(200),
                                                  "Zwiebeln": g(80), "Gurke": g(150)]
    ]

    /// Menge einer Zutat für `portions` Portionen des Gerichts; `nil`, wenn das Gericht oder die Zutat unbekannt ist.
    /// Gramm und Milliliter werden auf 5 gerundet, damit die Liste ruhig bleibt.
    nonisolated static func quantity(dish: String, ingredient: String, portions: Double) -> ShoppingQuantity? {
        guard portions.isFinite, portions > 0, let base = table[dish]?[ingredient] else { return nil }
        let value = base.value * portions
        switch base.kind {
        case .grams, .milliliters:
            return ShoppingQuantity(kind: base.kind, value: max(5, (value / 5).rounded() * 5))
        default:
            return ShoppingQuantity(kind: base.kind, value: value)
        }
    }
}
