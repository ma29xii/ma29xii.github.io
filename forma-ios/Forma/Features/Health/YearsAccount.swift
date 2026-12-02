import SwiftUI

/// Jahre-Konto: was der heutige Tag am Health Age ändert, aufgeteilt nach Faktoren.
/// Altern selbst zählt nicht mit: verglichen wird der Abstand zum echten Alter, heute gegen gestern.
struct YearsAccount: Equatable, Sendable {
    struct Posting: Equatable, Sendable {
        let id: String
        let title: String
        let years: Double
    }

    /// Unter dieser Grenze (Jahre) gilt ein Posten als unverändert.
    static let threshold = 0.005

    let years: Double
    /// Nach Wirkung sortiert, nur Posten über der Grenze.
    let postings: [Posting]

    init(today: BodyAge.Result, yesterday: BodyAge.Result) {
        years = today.difference - yesterday.difference
        let before = Dictionary(uniqueKeysWithValues: yesterday.factors.map { ($0.id, $0.years) })
        postings = today.factors
            .compactMap { factor -> Posting? in
                guard let old = before[factor.id] else { return nil }
                return Posting(id: factor.id, title: factor.title, years: (factor.years - old) * BodyAge.overlapDamping)
            }
            .filter { abs($0.years) >= Self.threshold }
            .sorted { abs($0.years) > abs($1.years) }
    }

    var isUnchanged: Bool { abs(years) < Self.threshold }

    /// „Heute −0,03 Jahre“ plus die zwei stärksten Posten, die in dieselbe Richtung wirken.
    var text: String {
        guard !isUnchanged else { return "Heute unverändert" }
        let sign = years < 0 ? "−" : "+"
        let head = "Heute \(sign)\(Format.number(abs(years), decimals: 2)) Jahre"
        let causes = postings.filter { ($0.years < 0) == (years < 0) }.prefix(2).map(\.title)
        return causes.isEmpty ? head : head + " · " + causes.joined(separator: ", ")
    }
}

extension HealthAgeTrend {
    /// Konto des heutigen Tages; nil, wenn heute oder gestern keine belastbare Schätzung hat.
    static func account(days: [DayMetrics], person: PersonInfo, sessions: [Session], now: Date) -> YearsAccount? {
        let cut = now.startOfDay.adding(days: -1)
        let earlier = days.filter { $0.date <= cut }
        guard earlier.count >= BodyAge.minimumDays,
              case .ready(let today) = outcome(days: days, person: person, sessions: sessions, now: now),
              case .ready(let yesterday) = outcome(days: earlier, person: person, sessions: sessions, now: cut)
        else { return nil }
        return YearsAccount(today: today, yesterday: yesterday)
    }
}

struct YearsAccountLine: View {
    let account: YearsAccount

    var body: some View {
        Text(account.text)
            .font(.formaCaptionStrong.monospacedDigit())
            .foregroundStyle(account.isUnchanged ? Theme.textSecondary : BodyAgeText.color(account.years))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("health.age.account")
    }
}
