import SwiftUI

/// Wochen-Mission: eine kleine Aufgabe pro Woche (Montag bis Sonntag) mit sichtbarem Fortschritt.
/// Die Aufgabe wechselt reihum mit der Kalenderwoche und rechnet nur aus Tageswerten, die ohnehin da sind.
struct WeeklyMission: Equatable {
    enum Kind: Int, CaseIterable, Sendable { case steps, sleep, training }

    let kind: Kind
    /// Wie viele Tage (Nächte, Trainingstage) es braucht.
    let target: Int
    /// Wie viele schon erreicht sind.
    let done: Int

    static let stepThreshold = 8_000.0
    static let sleepThreshold: TimeInterval = 7 * 3_600

    var title: String {
        switch kind {
        case .steps: "An \(target) Tagen \(Format.number(Self.stepThreshold)) Schritte"
        case .sleep: "In \(target) Nächten mindestens 7 Std. schlafen"
        case .training: "\(target) Trainingstage"
        }
    }

    var systemImage: String {
        switch kind {
        case .steps: "figure.walk"
        case .sleep: "moon.stars"
        case .training: "dumbbell"
        }
    }

    var fraction: Double { target > 0 ? min(1, Double(done) / Double(target)) : 0 }
    var isComplete: Bool { done >= target }
    var progressText: String { isComplete ? "Geschafft" : "\(done) von \(target)" }

    static func kind(forWeekOf date: Date, calendar: Calendar = .forma) -> Kind {
        let week = calendar.component(.weekOfYear, from: date)
        return Kind.allCases[week % Kind.allCases.count]
    }

    static func target(for kind: Kind) -> Int {
        switch kind {
        case .steps: 5
        case .sleep: 4
        case .training: 3
        }
    }

    /// `days` darf mehr als diese Woche enthalten. Tage im Urlaub oder bei Krankheit zählen nicht gegen dich:
    /// `pausedDays` senken das Ziel entsprechend (mindestens 1).
    static func make(now: Date, days: [DayMetrics], pausedDays: Set<Date> = [], calendar: Calendar = .forma) -> WeeklyMission {
        let kind = kind(forWeekOf: now, calendar: calendar)
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else {
            return WeeklyMission(kind: kind, target: target(for: kind), done: 0)
        }
        let inWeek = days.filter { $0.date >= week.start && $0.date < week.end && $0.date <= now }
        let done = inWeek.filter { qualifies($0, kind: kind) }.count
        let paused = pausedDays.filter { $0 >= week.start && $0 < week.end }.count
        return WeeklyMission(kind: kind, target: max(1, target(for: kind) - paused), done: done)
    }

    static func qualifies(_ day: DayMetrics, kind: Kind) -> Bool {
        switch kind {
        case .steps: (day.steps ?? 0) >= stepThreshold
        case .sleep: (day.sleep?.asleep ?? 0) >= sleepThreshold
        case .training: !day.workouts.isEmpty
        }
    }
}

struct WeeklyMissionCard: View {
    let days: [DayMetrics]
    let now: Date
    @AppStorage(DayModeStore.key) private var modeLog = ""

    var body: some View {
        let paused = DayModeLog(encoded: modeLog).pausedDays(from: now.adding(days: -7), to: now)
        let mission = WeeklyMission.make(now: now, days: days, pausedDays: paused)
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack {
                    Label("Wochen-Mission", systemImage: mission.systemImage)
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: Space.s2)
                    Text(mission.progressText)
                        .font(.formaCaptionStrong)
                        .foregroundStyle(mission.isComplete ? Theme.younger : Theme.textSecondary)
                }
                Text(mission.title).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                MetricScale(value: mission.fraction * 100, tint: mission.isComplete ? Theme.younger : Theme.strain)
                    .frame(height: 10)
                    .accessibilityHidden(true)
            }
            .padding(Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wochen-Mission")
        .accessibilityValue("\(mission.title), \(mission.progressText)")
        .accessibilityIdentifier("today.mission")
    }
}
