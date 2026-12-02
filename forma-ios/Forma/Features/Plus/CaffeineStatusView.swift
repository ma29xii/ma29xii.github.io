import SwiftUI

/// Koffein-Kurve und Cut-off (Schlaf-Hinweis). Rechnet mit `Caffeine` (HWZ 5 h, Rest ≤ 33 mg beim Zubettgehen, Heuristik).
struct CaffeineStatusView: View {
    let intakes: [Caffeine.Intake]
    let bedtime: Date?
    /// Annahme für die nächste Dosis (eine Tasse).
    private let nextDose = CaffeineKind.cup.milligrams
    @State private var showsExplanation = false

    var body: some View {
        let now = Date.now
        let left = Caffeine.remaining(intakes, at: now)
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack {
                Text("Jetzt im Körper").formaLabelStyle()
                Spacer()
                Text("\(Format.number(left)) mg").font(.formaNumber.monospacedDigit())
            }
            if let bedtime, bedtime > now {
                let atBed = Caffeine.remaining(intakes, at: bedtime)
                let latest = Caffeine.latestTime(milligrams: nextDose + atBed, bedtime: bedtime)
                curve(from: now, to: bedtime)
                    .frame(height: 40)
                    .accessibilityHidden(true)
                Text(atBed > Caffeine.bedtimeLimitMg
                     ? "Zur Bettzeit noch \(Format.number(atBed)) mg. Heute besser kein Koffein mehr."
                     : "Letzte Tasse bis \(latest.formatted(.dateTime.hour().minute().locale(.german))) Uhr.")
                    .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("plus.caffeine.cutoff")
            }
            DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                Text(Caffeine.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary).padding(.top, Space.s1)
            }
            .font(.formaCaptionStrong)
            .frame(minHeight: 44)
        }
    }

    /// Stündliche Balken des Restkoffeins bis zur Bettzeit; die Linie zeigt die 33-mg-Grenze.
    private func curve(from start: Date, to end: Date) -> some View {
        let hours = max(1, min(18, Int(end.timeIntervalSince(start) / 3600)))
        let values = (0...hours).map { Caffeine.remaining(intakes, at: start.addingTimeInterval(Double($0) * 3600)) }
        let top = max(values.max() ?? 0, Caffeine.bedtimeLimitMg * 1.5)
        return GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(values.indices, id: \.self) { index in
                        Capsule().fill(Theme.warning.opacity(index == 0 ? 0.95 : 0.6))
                            .frame(height: max(2, proxy.size.height * min(1, values[index] / top)))
                            .frame(maxWidth: .infinity)
                    }
                }
                Rectangle().fill(Theme.textSecondary.opacity(0.6)).frame(height: 1)
                    .offset(y: -proxy.size.height * Caffeine.bedtimeLimitMg / top)
            }
        }
    }
}
