import SwiftData
import SwiftUI

/// Wochen-, Monats- und Jahresrückblick (Schlaf, Training, Essen, Gewicht). Rechnet nur mit dem, was gemessen oder
/// eingetragen wurde; fehlende Tage zählen nicht als null.
enum PeriodReview {
    enum Span: String, CaseIterable, Sendable {
        case week, month, year

        var days: Int { self == .week ? 7 : self == .month ? 30 : 365 }
        var menuTitle: String { self == .week ? "Woche" : self == .month ? "Monat" : "Jahr (Wrapped)" }
        /// Der Satz, den der Menüpunkt als Frage sendet; `request(_:)` erkennt ihn.
        var question: String { self == .week ? "Wochenrückblick" : self == .month ? "Monatsrückblick" : "Jahresrückblick" }
        var title: String { self == .week ? "Wochenrückblick" : self == .month ? "Monatsrückblick" : "Dein Jahr" }
    }

    /// Ein Tag, auf Rohwerte reduziert. `nil` heißt: nicht gemessen oder nicht eingetragen.
    struct Day: Equatable, Sendable {
        var date: Date
        var sleep: TimeInterval?
        var trained: Bool
        var kcal: Double?
        var weightKg: Double?
    }

    struct Summary: Equatable, Sendable {
        var span: Span
        var nights: Int
        var averageSleep: TimeInterval?
        var trainingDays: Int
        var foodDays: Int
        var averageKcal: Int?
        var weightChange: Double?
        var longestStreak: Int
        /// Monat mit den meisten Trainingstagen (1...12), nur beim Jahresrückblick.
        var bestMonth: Int?

        var isEmpty: Bool { nights == 0 && trainingDays == 0 && foodDays == 0 && weightChange == nil }
    }

    /// Bitte um einen Rückblick. „Wochenplan“ ist kein Rückblick.
    static func request(_ question: String) -> Span? {
        let q = question.lowercased()
        if q.contains("wrapped") || q.contains("jahresrückblick") || q.contains("jahresrueckblick")
            || q.contains("mein jahr") { return .year }
        if q.contains("monatsrückblick") || q.contains("monatsrueckblick") || q.contains("mein monat")
            || q.contains("letzten monat") { return .month }
        if q.contains("wochenrückblick") || q.contains("wochenrueckblick") || q.contains("meine woche")
            || q.contains("letzte woche") { return q.contains("plan") ? nil : .week }
        return nil
    }

    static func summary(_ span: Span, days: [Day], now: Date = .now, calendar: Calendar = .forma) -> Summary {
        let end = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -(span.days - 1), to: end) ?? end
        let inRange = days.filter { $0.date >= start && $0.date < (calendar.date(byAdding: .day, value: 1, to: end) ?? end) }
            .sorted { $0.date < $1.date }

        let sleeps = inRange.compactMap(\.sleep).filter { $0 > 0 && $0 <= 24 * 3600 }
        let kcals = inRange.compactMap(\.kcal).filter { $0 > 0 }
        let weights = inRange.compactMap(\.weightKg).filter { (1...500).contains($0) }

        var streak = 0, best = 0
        for day in inRange { streak = day.trained ? streak + 1 : 0; best = max(best, streak) }

        var bestMonth: Int?
        if span == .year {
            var perMonth: [Int: Int] = [:]
            for day in inRange where day.trained { perMonth[calendar.component(.month, from: day.date), default: 0] += 1 }
            bestMonth = perMonth.max { ($0.value, -$0.key) < ($1.value, -$1.key) }?.key
        }
        return Summary(
            span: span, nights: sleeps.count,
            averageSleep: sleeps.isEmpty ? nil : sleeps.reduce(0, +) / Double(sleeps.count),
            trainingDays: inRange.filter(\.trained).count,
            foodDays: kcals.count,
            averageKcal: kcals.isEmpty ? nil : Int((kcals.reduce(0, +) / Double(kcals.count)).rounded()),
            weightChange: weights.count >= 2 ? weights[weights.count - 1] - weights[0] : nil,
            longestStreak: best, bestMonth: bestMonth)
    }

    /// Kurze Zeilen für die Karte und die Textantwort. Nur Gemessenes, nichts erfunden.
    static func lines(_ s: Summary, calendar: Calendar = .forma) -> [String] {
        var out: [String] = []
        if let sleep = s.averageSleep { out.append("Schlaf: im Schnitt \(Format.duration(sleep)) (\(s.nights) Nächte gemessen)") }
        if s.trainingDays > 0 {
            var line = "Training: \(s.trainingDays) \(s.trainingDays == 1 ? "Tag" : "Tage")"
            if s.longestStreak >= 2 { line += ", am Stück bis zu \(s.longestStreak)" }
            out.append(line)
        }
        if let kcal = s.averageKcal { out.append("Essen: im Schnitt \(kcal) kcal an \(s.foodDays) eingetragenen Tagen") }
        if let change = s.weightChange {
            let sign = change > 0 ? "+" : change < 0 ? "−" : "±"
            out.append("Gewicht: \(sign)\(Format.number(abs(change), decimals: 1)) kg")
        }
        if let month = s.bestMonth, s.trainingDays > 0 {
            out.append("Stärkster Monat: \(calendar.monthSymbols[month - 1])")
        }
        return out
    }

    static func answer(_ s: Summary) -> String {
        let rows = lines(s)
        guard !rows.isEmpty else {
            return "Für diesen Zeitraum habe ich noch keine Daten. Sobald Schlaf, Training, Essen oder Gewicht da sind, rechne ich den Rückblick."
        }
        return s.span.title + ":\n" + rows.map { "• " + $0 }.joined(separator: "\n")
    }
}

/// Rückblick als Karte: holt Essen, Gewicht und Trainings aus dem Speicher, Schlaf und Workouts aus dem DataHub.
struct PeriodReviewCard: View {
    let span: PeriodReview.Span

    @Environment(DataHub.self) private var hub
    @Query private var foods: [FoodEntry]
    @Query private var weights: [FoodWeightEntry]
    @Query private var sessions: [WorkoutSession]

    init(span: PeriodReview.Span, now: Date = .now) {
        self.span = span
        let start = Calendar.forma.date(byAdding: .day, value: -span.days, to: now) ?? now
        _foods = Query(filter: #Predicate<FoodEntry> { $0.date >= start })
        _weights = Query(filter: #Predicate<FoodWeightEntry> { $0.date >= start }, sort: \.date)
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.start >= start })
    }

    private var summary: PeriodReview.Summary {
        let cal = Calendar.forma
        var days: [Date: PeriodReview.Day] = [:]
        func edit(_ date: Date, _ change: (inout PeriodReview.Day) -> Void) {
            let key = cal.startOfDay(for: date)
            var day = days[key] ?? .init(date: key, sleep: nil, trained: false, kcal: nil, weightKg: nil)
            change(&day)
            days[key] = day
        }
        for day in hub.days {
            edit(day.date) { $0.sleep = day.sleep?.asleep; $0.trained = $0.trained || !day.workouts.isEmpty }
        }
        for session in sessions { edit(session.start) { $0.trained = true } }
        for food in foods { if let e = food.energy { edit(food.date) { $0.kcal = ($0.kcal ?? 0) + e } } }
        for weight in weights { edit(weight.date) { $0.weightKg = weight.kilograms } }
        return PeriodReview.summary(span, days: Array(days.values))
    }

    var body: some View {
        let s = summary
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(span.title).font(.headline)
            if hub.isSample {
                Text("Mit Beispieldaten gibt es keinen Rückblick.").foregroundStyle(Theme.textSecondary)
            } else if s.isEmpty {
                Text("Noch keine Daten in diesem Zeitraum.").foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(PeriodReview.lines(s), id: \.self) { Text($0).font(.subheadline) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.s4)
        .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.plate))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("coach.periodreview.\(span.rawValue)")
    }
}
