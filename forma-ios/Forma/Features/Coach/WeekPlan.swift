import Foundation

/// Der Wochenplan: Training, Schlaf und (aus dem Essensplan) Essen für sieben Tage. Reine Rechnung ohne erfundene Werte.
/// `quality` sagt ehrlich, wie viel Daten dahinterstehen.
struct WeekPlan: Equatable, Sendable {
    enum Quality: String, Sendable { case basis = "Basis", genau = "Genau" }
    enum Kind: Equatable, Sendable { case train(hard: Bool), rest }

    struct Day: Equatable, Sendable, Identifiable {
        var date: Date
        var kind: Kind
        /// Wie viele Minuten früher als sonst ins Bett, wegen Schlafschuld und hartem Training am Tag danach.
        var bedtimeEarlierMinutes = 0
        var busyMinutes: Double?
        /// Kommt vom Essensplan (forma-food). Ohne Angabe bleibt es leer, nichts wird geschätzt.
        var mealSummary: String?
        var id: Date { date }
    }

    var days: [Day]
    var quality: Quality
}

/// Die Coach-Antwort auf „Plane meine Woche“. Ohne Kalender, darum immer „Basis“, und das steht dabei.
enum WeekPlanText {
    static func isRequest(_ question: String) -> Bool {
        let q = question.lowercased()
        return q.contains("wochenplan") || (q.contains("woche") && (q.contains("plan") || q.contains("trainier")))
    }

    static func answer(_ c: CoachEngine.Context, now: Date = .now, calendar: Calendar = .forma) -> String {
        let start = WeekPlanner.weekStart(for: now, calendar: calendar)
        let recovery = c.recoveryAvailable ? c.scores.recovery : nil
        var plan = WeekPlanner.plan(.init(weekStart: start, recovery: recovery, sleepDebtHours: (c.sleepDebt ?? 0) / 3600,
                                          historyDays: c.history.count, busyMinutes: nil,
                                          sessionsPerWeek: c.personal.learned.sessionsPerWeek ?? 3,
                                          preferredWeekdays: c.personal.learned.preferredWeekdays), calendar: calendar)
        plan = WeekPlanner.moveIfBadNight(plan, today: now, recovery: recovery, calendar: calendar)
        let lines = plan.days.map { day in
            let name = day.date.formatted(.dateTime.weekday(.wide).locale(.german))
            let extra = day.bedtimeEarlierMinutes > 0 ? ", \(day.bedtimeEarlierMinutes) min früher ins Bett" : ""
            return "\(name): \(WeekPlanCard.title(day.kind))\(extra)"
        }
        return "Wochenplan (\(plan.quality.rawValue), ohne Kalender):\n" + lines.joined(separator: "\n")
            + "\n\nMit deinem Kalender lege ich das Training auf freie Tage. Das stellst du im Wochenplan auf Today ein."
    }
}

enum WeekPlanner {
    struct Input: Sendable {
        var weekStart: Date
        /// Erholung heute, falls bekannt.
        var recovery: Int?
        var sleepDebtHours: Double
        /// Wie viele Tage Verlauf vorliegen.
        var historyDays: Int
        /// Belegte Minuten je Tag (sieben Einträge), `nil` ohne Kalender-Erlaubnis.
        var busyMinutes: [Double]?
        var sessionsPerWeek = 3
        /// Wochentage (Montag = 0), an denen du erfahrungsgemäß trainierst (`CoachLearning`). Sie kommen bei gleich freien Tagen zuerst dran.
        var preferredWeekdays: [Int] = []
    }

    static let lowRecovery = 34
    /// Ab so vielen Tagen Verlauf mit Erholung und Kalender heißt der Plan „Genau“.
    static let preciseHistoryDays = 14

    static func weekStart(for date: Date, calendar: Calendar = .forma) -> Date {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day) + 5) % 7 // Montag = 0
        return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
    }

    static func plan(_ input: Input, calendar: Calendar = .forma) -> WeekPlan {
        let busy = input.busyMinutes.flatMap { $0.count == 7 ? $0 : nil }
        // Höchstens vier Trainingstage, sonst lägen zwei nebeneinander.
        let count = min(max(input.sessionsPerWeek, 2), 4)
        let preferred = input.preferredWeekdays
        func rank(_ index: Int) -> Int { preferred.firstIndex(of: index) ?? preferred.count }
        let order = (0..<7).sorted { (busy?[$0] ?? 0, rank($0), $0) < (busy?[$1] ?? 0, rank($1), $1) }
        var chosen: [Int] = []
        for index in order where chosen.count < count && !chosen.contains(where: { abs($0 - index) < 2 }) {
            chosen.append(index)
        }
        chosen.sort()
        let tired = input.sleepDebtHours > 3 || (input.recovery ?? 100) < lowRecovery
        let hardLimit = tired ? 1 : 2
        let hard = Set(chosen.sorted { (busy?[$0] ?? 0, $0) < (busy?[$1] ?? 0, $1) }.prefix(hardLimit))
        let days = (0..<7).map { index -> WeekPlan.Day in
            let date = calendar.date(byAdding: .day, value: index, to: input.weekStart) ?? input.weekStart
            let kind: WeekPlan.Kind = chosen.contains(index) ? .train(hard: hard.contains(index)) : .rest
            let beforeHard = hard.contains(index + 1)
            let earlier = input.sleepDebtHours > 2 ? 30 : (input.sleepDebtHours > 0.5 && beforeHard ? 15 : 0)
            return WeekPlan.Day(date: date, kind: kind, bedtimeEarlierMinutes: earlier, busyMinutes: busy?[index])
        }
        let precise = busy != nil && input.recovery != nil && input.historyDays >= preciseHistoryDays
        return WeekPlan(days: days, quality: precise ? .genau : .basis)
    }

    /// Schlechte Nacht: Das harte Training heute wird locker und wandert auf den nächsten lockeren Trainingstag.
    static func moveIfBadNight(_ plan: WeekPlan, today: Date, recovery: Int?, calendar: Calendar = .forma) -> WeekPlan {
        guard let recovery, recovery < lowRecovery,
              let index = plan.days.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: today) }),
              plan.days[index].kind == .train(hard: true) else { return plan }
        var result = plan
        result.days[index].kind = .train(hard: false)
        if let next = result.days.indices.first(where: { $0 > index && result.days[$0].kind == .train(hard: false) }) {
            result.days[next].kind = .train(hard: true)
        }
        return result
    }
}
