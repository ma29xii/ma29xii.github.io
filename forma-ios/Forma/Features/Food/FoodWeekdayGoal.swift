import Foundation

/// Kalorienziel je Wochentag: ein Aufschlag oder Abzug in kcal pro Wochentag auf das Tagesziel.
enum FoodWeekdayGoal {
    static let key = "forma.food.weekdayOffsets"
    static let range: ClosedRange<Double> = -1_000...1_000
    static let step = 50.0
    /// Das Ziel fällt auch mit Abzug nicht unter diese Grenze.
    static let floor = 800.0

    /// Sieben Werte, Index 0 = Sonntag (Kalender-Wochentag 1). Fehlende oder ungültige Werte zählen als 0.
    nonisolated static func offsets(_ raw: String) -> [Double] {
        let parts = raw.split(separator: ",", omittingEmptySubsequences: false)
        return (0..<7).map { index in
            guard index < parts.count, let value = Double(parts[index]), value.isFinite else { return 0 }
            return min(range.upperBound, max(range.lowerBound, value))
        }
    }

    nonisolated static func encode(_ offsets: [Double]) -> String {
        (0..<7).map { String(Int((($0 < offsets.count ? offsets[$0] : 0)).rounded())) }.joined(separator: ",")
    }

    nonisolated static func offset(on day: Date, raw: String, calendar: Calendar) -> Double {
        offsets(raw)[calendar.component(.weekday, from: day) - 1]
    }

    /// Tagesziel mit Wochentags-Anpassung; ohne Anpassung bleibt es unverändert.
    nonisolated static func adjusted(_ target: Double, on day: Date, raw: String, calendar: Calendar) -> Double {
        let shift = offset(on: day, raw: raw, calendar: calendar)
        guard shift != 0 else { return target }
        return max(floor, target + shift)
    }
}

/// Tagebuch als CSV (Semikolon, Komma als Dezimalzeichen: öffnet in deutschem Excel direkt).
enum FoodCSV {
    static let header = ["Datum", "Mahlzeit", "Name", "Marke", "Menge", "Einheit", "kcal", "Eiweiß g",
                         "Kohlenhydrate g", "Fett g", "Zucker g", "Ballaststoffe g", "Salz g", "Alkohol g"]

    nonisolated static func export(_ entries: [FoodEntry], calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let rows = entries.sorted { $0.date < $1.date }.map { entry in
            [formatter.string(from: entry.date), entry.meal.title, entry.name, entry.brand ?? "",
             number(entry.amount), entry.unit, number(entry.energy), number(entry.protein),
             number(entry.carbohydrates), number(entry.fat), number(entry.sugar), number(entry.fiber),
             number(entry.salt), number(entry.alcoholGrams)]
        }
        return ([header] + rows).map { $0.map(field).joined(separator: ";") }.joined(separator: "\n") + "\n"
    }

    nonisolated private static func number(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        return String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// Maskiert Trenner und Anführungszeichen; Zeilen, die mit = + - @ beginnen, würde Excel als Formel lesen.
    nonisolated private static func field(_ text: String) -> String {
        var value = text
        if let first = value.first, "=+-@".contains(first) { value = "'" + value }
        guard value.contains(where: { ";\"\n\r".contains($0) }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
