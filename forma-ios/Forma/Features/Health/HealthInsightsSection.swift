import SwiftUI

/// Zwei ruhige Abschnitte unter den Messwerten: „Dein Tag-Zwilling“ (ähnlichster früherer Morgen) und „Zeitkapsel“
/// (heute gegen vor 1 Monat, 3 Monaten, 1 Jahr). Rechnung aus `DayTwinFinder` und `TimeCapsule`; ohne Glaskasten.
/// Erscheint nur mit echten Daten und mindestens 14 Tagen Historie (Tag-Zwilling) beziehungsweise passendem Vergleichstag.
struct HealthInsightsSection: View {
    @Environment(DataHub.self) private var hub

    var body: some View {
        if !hub.isSample {
            let calendar = Calendar.forma
            let today = calendar.startOfDay(for: .now)
            let days = hub.longDays
            let twins = twinMatches(days: days, today: today)
            let lines = capsuleLines(days: days, today: today, calendar: calendar)
            if !twins.isEmpty || !lines.isEmpty {
                VStack(alignment: .leading, spacing: Space.s5) {
                    if let best = twins.first { twin(best, all: twins) }
                    if !lines.isEmpty { capsule(lines) }
                }
                .accessibilityIdentifier("health.insights")
            }
        }
    }

    // MARK: Rechnung

    private func twinMatches(days: [DayMetrics], today: Date) -> [DayTwinFinder.Treffer] {
        guard let now = days.last(where: { $0.date == today }) else { return [] }
        let target = TwinDay(date: now.date, hrv: now.hrv, restingHR: now.restingHR,
                             sleepHours: now.sleep.map { $0.asleep / 3600 })
        let history = days.filter { $0.date < today }.map { day in
            TwinDay(date: day.date, hrv: day.hrv, restingHR: day.restingHR, sleepHours: day.sleep.map { $0.asleep / 3600 },
                    nextDayRecovery: hub.snapshot(on: day.date.adding(days: 1))?.recovery.map(Double.init))
        }
        return DayTwinFinder.finde(heute: target, historie: history)
    }

    private func capsuleLines(days: [DayMetrics], today: Date, calendar: Calendar) -> [TimeCapsule.Zeile] {
        guard let now = days.last(where: { $0.date == today }) else { return [] }
        func capsule(_ day: DayMetrics) -> CapsuleDay { CapsuleDay(date: day.date, restingHR: day.restingHR, hrv: day.hrv) }
        return TimeCapsule.zeilen(heute: capsule(now), historie: days.filter { $0.date < today }.map(capsule), calendar: calendar)
    }

    // MARK: Anzeige

    private func twin(_ best: DayTwinFinder.Treffer, all: [DayTwinFinder.Treffer]) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                DashboardHeading(title: "Dein Tag-Zwilling")
                Spacer(minLength: Space.s2)
                Text("\(best.aehnlichkeit) % ähnlich")
                    .font(.formaCaptionStrong.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
            Text("Am \(best.tag.date.formatted(.dateTime.day().month(.wide))) warst du fast gleich drauf: HRV \(Int(best.tag.hrv ?? 0)), Ruhepuls \(Int(best.tag.restingHR ?? 0)), Schlaf \(Format.number(best.tag.sleepHours ?? 0, decimals: 1)) h.")
                .font(.formaBody)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let recovery = DayTwinFinder.erwarteteErholung(all) {
                Text("Danach lag deine Erholung im Schnitt bei \(Int(recovery.rounded())).")
                    .font(.formaRowTitle)
            }
            let tips = DayTwinFinder.empfehlung(all).prefix(3)
            if !tips.isEmpty {
                Text("Das lief an den besten Tagen: \(tips.joined(separator: ", ")).")
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text("Ähnlichkeit, kein Beweis für Ursache und Wirkung.")
                .font(.formaMicro)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("health.twin")
    }

    private func capsule(_ lines: [TimeCapsule.Zeile]) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            DashboardHeading(title: "Zeitkapsel")
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline) {
                    Text("\(line.name), \(line.vergleich)")
                        .font(.formaBody)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Space.s2)
                    Text(signed(line.diff, unit: line.einheit))
                        .font(.formaValue)
                        .foregroundStyle(tint(line.besser))
                }
                .frame(minHeight: 28)
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("health.capsule")
    }

    private func signed(_ value: Double, unit: String) -> String {
        let rounded = (value * 10).rounded() / 10
        let sign = rounded == 0 ? "" : (rounded < 0 ? "−" : "+")
        return sign + Format.number(abs(rounded), decimals: 1) + " " + unit
    }

    private func tint(_ better: Bool?) -> Color {
        guard let better else { return Theme.textSecondary }
        return better ? Theme.younger : Theme.older
    }
}
