import Foundation

/// Langzeit-Gewohnheiten des Coachs: Aus den letzten 56 abgeschlossenen Tagen wird jedes Mal neu gerechnet, wie du wirklich
/// lebst (Schlaf, Schritte, Trainingsrhythmus). Nur Gemessenes zählt; Tage ohne Daten zählen nicht als Ruhetag.
/// Die gelernten Werte fließen in den Kontext des Coachs und in die Rechnung des Wochenplans.
enum CoachLearning {
    static let key = "forma.coach.learned.v1"
    /// Ab so vielen Tagen mit Daten gelten Gewohnheiten als gelernt.
    static let minDays = 14
    /// Ab so vielen Tagen gibt es überhaupt eine Zeile für den Coach.
    static let minDaysForLines = 7

    struct Learned: Codable, Equatable, Sendable {
        /// Tage mit mindestens einem Messwert oder Training, die schon eingerechnet sind.
        var days = 0
        var sleepSum = 0.0
        var sleepNights = 0
        var stepsSum = 0.0
        var stepsDays = 0
        var trainedDays = 0
        /// Je Wochentag (Montag = 0): wie oft gesehen, wie oft trainiert.
        var weekdaySeen = Array(repeating: 0, count: 7)
        var weekdayTrained = Array(repeating: 0, count: 7)
        /// Letzter eingerechneter Tag („2026-12-03“), damit nichts doppelt zählt.
        var lastDay: String?

        var averageSleep: TimeInterval? { sleepNights >= 5 ? sleepSum / Double(sleepNights) : nil }
        var averageSteps: Int? { stepsDays >= 5 ? Int((stepsSum / Double(stepsDays)).rounded()) : nil }

        /// Trainingstage pro Woche, gerundet; erst mit genug Tagen. Passt in den Bereich des Wochenplans.
        var sessionsPerWeek: Int? {
            guard days >= CoachLearning.minDays else { return nil }
            return min(max(Int((Double(trainedDays) / Double(days) * 7).rounded()), 2), 4)
        }

        /// Wochentage (Montag = 0), an denen du meistens trainierst, die häufigsten zuerst.
        var preferredWeekdays: [Int] {
            guard days >= CoachLearning.minDays else { return [] }
            return (0..<7).filter { weekdaySeen[$0] >= 2 && Double(weekdayTrained[$0]) / Double(weekdaySeen[$0]) >= 0.5 }
                .sorted { (Double(weekdayTrained[$0]) / Double(weekdaySeen[$0]), -$0) > (Double(weekdayTrained[$1]) / Double(weekdaySeen[$1]), -$1) }
        }
    }

    /// Ein abgeschlossener Tag, auf Rohwerte reduziert. `nil`: nicht gemessen.
    struct Day: Equatable, Sendable {
        var date: Date
        var sleep: TimeInterval?
        var steps: Double?
        var trained: Bool
        var hasData: Bool { (sleep ?? 0) > 0 || (steps ?? 0) > 0 || trained }
    }

    nonisolated static func dayKey(_ date: Date, calendar: Calendar = .forma) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Rechnet neue, abgeschlossene Tage ein (älter als heute, jünger als der letzte eingerechnete). Rein und testbar.
    nonisolated static func folded(_ state: Learned, days: [Day], now: Date = .now, calendar: Calendar = .forma) -> Learned {
        var next = state
        let today = dayKey(now, calendar: calendar)
        let fresh = days.map { (key: dayKey($0.date, calendar: calendar), day: $0) }
            .filter { $0.key < today && $0.key > (state.lastDay ?? "") && $0.day.hasData }
            .sorted { $0.key < $1.key }
        for (key, day) in fresh {
            next.days += 1
            if let sleep = day.sleep, sleep > 0, sleep <= 24 * 3600 { next.sleepSum += sleep; next.sleepNights += 1 }
            if let steps = day.steps, steps > 0 { next.stepsSum += steps; next.stepsDays += 1 }
            let weekday = (calendar.component(.weekday, from: day.date) + 5) % 7
            next.weekdaySeen[weekday] += 1
            if day.trained { next.trainedDays += 1; next.weekdayTrained[weekday] += 1 }
            next.lastDay = key
        }
        return next
    }

    /// Wie weit zurück gelernt wird: immer die letzten 56 Tage, jedes Mal neu gerechnet. So zählen nachgelieferte Tage
    /// mit, und ein gestern unvollständiger Tag wird heute mit dem vollen Wert korrigiert.
    static let windowDays = 56
    /// Tag („2026-12-03“), bis zu dem „Gedächtnis zurücksetzen“ alles vergessen hat. Ältere Tage zählen nicht mehr.
    static let resetKey = "forma.coach.learned.resetDay"

    /// Rein: die letzten `windowDays` abgeschlossenen Tage nach dem Reset, frisch gerechnet.
    nonisolated static func computed(days: [Day], now: Date = .now, ignoringUpTo reset: String? = nil,
                                     calendar: Calendar = .forma) -> Learned {
        let start = calendar.date(byAdding: .day, value: -windowDays, to: calendar.startOfDay(for: now)) ?? now
        let startKey = dayKey(start, calendar: calendar)
        let usable = days.filter { dayKey($0.date, calendar: calendar) >= startKey && dayKey($0.date, calendar: calendar) > (reset ?? "") }
        return folded(Learned(), days: usable, now: now, calendar: calendar)
    }

    /// Der zuletzt gerechnete Stand (für Ansichten ohne eigene Tagesdaten, z. B. die Wochenplan-Kachel).
    static func load(from store: UserDefaults = .standard) -> Learned {
        guard let data = store.data(forKey: key), let value = try? JSONDecoder().decode(Learned.self, from: data) else { return Learned() }
        return value
    }

    @discardableResult
    static func update(with days: [Day], store: UserDefaults = .standard, now: Date = .now) -> Learned {
        let next = computed(days: days, now: now, ignoringUpTo: store.string(forKey: resetKey))
        if next != load(from: store), let data = try? JSONEncoder().encode(next) { store.set(data, forKey: key) }
        return next
    }

    /// Name, den die Einstellungen benutzen: vergisst alles Gelernte.
    static func forget(in store: UserDefaults = .standard) { reset(in: store) }

    /// „Gedächtnis zurücksetzen“: vergisst Gewohnheiten und gemerkte Sätze. Tage bis einschließlich heute zählen nicht mehr.
    static func reset(in store: UserDefaults = .standard, now: Date = .now) {
        store.removeObject(forKey: key)
        store.set(dayKey(now), forKey: resetKey)
        store.removeObject(forKey: CoachMemory.factsKey)
    }

    /// Zeilen für den Kontext des Coachs. Leer, solange zu wenig Tage da sind.
    nonisolated static func lines(_ learned: Learned, calendar: Calendar = .forma) -> [String] {
        guard learned.days >= minDaysForLines else { return [] }
        var parts: [String] = []
        if let sleep = learned.averageSleep { parts.append("Schlaf im Schnitt \(Format.duration(sleep))") }
        if let steps = learned.averageSteps { parts.append("\(Format.number(Double(steps))) Schritte pro Tag") }
        if let perWeek = learned.sessionsPerWeek { parts.append("trainiert etwa \(perWeek)-mal pro Woche") }
        let names = learned.preferredWeekdays.prefix(3).map { calendar.weekdaySymbols[($0 + 1) % 7] }
        if !names.isEmpty { parts.append("meist am " + names.joined(separator: ", ")) }
        guard !parts.isEmpty else { return [] }
        return ["Langzeit, aus \(learned.days) Tagen gelernt: " + parts.joined(separator: "; ")]
    }
}
