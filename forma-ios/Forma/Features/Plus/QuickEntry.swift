import Foundation
import SwiftData

/// Eine Eingabe im Coach-Feld, die kein Gespräch ist, sondern ein Eintrag: „Wasser 500“, „Gewicht 82,4“, „Kaffee“.
/// Sie wird erkannt, als Karte gezeigt und erst nach „Speichern“ eingetragen.
enum QuickEntry: Equatable, Sendable {
    case water(milliliters: Double)
    case weight(kilograms: Double)
    case caffeine(CaffeineKind)
    /// Freitext wie 2 Eier und Toast. Die Nährwerte kennt nur der Tracker, darum öffnet die Karte dort die Suche.
    case meal(items: [String])
    /// Eine Erinnerung nach so vielen Minuten, als lokale Mitteilung.
    case timer(minutes: Int)

    static let waterRange = 50.0...3000.0
    static let weightRange = 20.0...400.0
    static let timerRange = 1...720

    static func parse(_ text: String) -> QuickEntry? {
        let original = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = original.lowercased().replacingOccurrences(of: ",", with: ".")
        if let m = line.wholeMatch(of: /(?:timer|wecker|erinnere\s+mich)\s*(?:in|auf|für)?\s*(\d+)\s*(min|minuten?|stunden?|std|h)\.?/) {
            let minutes = (Int(m.1) ?? 0) * (m.2.hasPrefix("m") ? 1 : 60)
            if timerRange.contains(minutes) { return .timer(minutes: minutes) }
        }
        if let m = line.wholeMatch(of: /(?:ein(?:e|en)?\s+)?(kaffee|espresso)(?:\s+getrunken)?/) {
            return .caffeine(m.1 == "espresso" ? .espresso : .cup)
        }
        if let m = line.wholeMatch(of: /(?:ich\s+wiege\s*|gewicht\s*)(\d{2,3}(?:\.\d{1,2})?)\s*(?:kg)?/),
           let kg = Double(m.1), weightRange.contains(kg) {
            return .weight(kilograms: kg)
        }
        // Wasser braucht ein Signalwort oder eine Einheit; eine nackte Zahl bleibt eine Frage.
        if let m = line.wholeMatch(of: /(?:wasser\s*)?(\d+(?:\.\d+)?)\s*(ml|l|liter)?\s*(?:wasser)?(?:\s+getrunken)?/),
           line.contains("wasser") || m.2 != nil,
           let number = Double(m.1) {
            let ml = (m.2 == "l" || m.2 == "liter") ? number * 1000 : number
            if waterRange.contains(ml) { return .water(milliliters: ml) }
        }
        // Gesprochen kommt „Zwei Eier, Toast, Kaffee“: Zahlwörter werden Ziffern, ein Einleitungssatz fällt weg.
        let spoken = Self.digitsForNumberWords(original)
        if !spoken.contains("?"), spoken.lowercased().wholeMatch(of: /\d+\s+[a-zäöüß][a-zäöüß0-9\s,\-]*/) != nil {
            let items = spoken.components(separatedBy: ",").flatMap { $0.components(separatedBy: " und ") }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if items.count >= 2, items.count <= 6 { return .meal(items: items) }
        }
        return nil
    }

    /// „Ich hatte zwei Eier und einen Toast“ wird zu „2 Eier und 1 Toast“. Nur Zahlen bis zehn, mehr spricht niemand.
    static func digitsForNumberWords(_ text: String) -> String {
        var result = text.replacingOccurrences(of: #"(?i)^\s*(ich\s+(hatte|habe|aß)|zum\s+\w+\s+(gab\s+es|hatte\s+ich))\s+"#,
                                               with: "", options: .regularExpression)
        let words = ["ein": 1, "eine": 1, "einen": 1, "einem": 1, "zwei": 2, "drei": 3, "vier": 4, "fünf": 5,
                     "sechs": 6, "sieben": 7, "acht": 8, "neun": 9, "zehn": 10]
        for (word, number) in words {
            result = result.replacingOccurrences(of: "(?i)(?<=^|[,\\s])\(word)(?=\\s)", with: String(number), options: .regularExpression)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Nur Wasser, Gewicht und Koffein lassen sich ohne Nachschlagen speichern.
    var savesDirectly: Bool {
        if case .timer = self { return true }
        if case .meal = self { return false }
        return true
    }

    var summary: String {
        switch self {
        case .water(let ml): "\(Int(ml.rounded())) ml Wasser"
        case .weight(let kg): "\(kg.formatted(.number.precision(.fractionLength(0...1)).locale(.german))) kg Gewicht"
        case .caffeine(let kind): kind == .cup ? "1 Tasse Kaffee" : "1 Espresso"
        case .meal(let items): items.joined(separator: ", ")
        case .timer(let minutes): minutes >= 60 && minutes % 60 == 0 ? "Timer: \(minutes / 60) h" : "Timer: \(minutes) min"
        }
    }

    var systemImage: String { action?.systemImage ?? "timer" }

    /// Das Blatt, das „Ändern“ öffnet. Ein Timer hat keins.
    var action: QuickAction? {
        switch self {
        case .water: .water
        case .weight: .weight
        case .caffeine: .caffeine
        case .meal: .track
        case .timer: nil
        }
    }

    @MainActor
    func save(in context: ModelContext, widgetSync: Bool) {
        switch self {
        case .water(let ml):
            context.insert(FoodWaterEntry(milliliters: ml))
            try? context.save()
            WaterWidgetSync.sync(in: context, enabled: widgetSync)
        case .weight(let kg):
            context.insert(FoodWeightEntry(kilograms: kg))
            try? context.save()
        case .caffeine(let kind):
            context.insert(CaffeineEntry(kind: kind))
            try? context.save()
        case .meal:
            break
        case .timer(let minutes):
            Task { await QuickTimer.schedule(minutes: minutes) }
        }
    }
}
