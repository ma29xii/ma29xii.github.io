import SwiftUI

/// Ein vergangener Tag als Vergleichspunkt. Eigener Typ, damit die Datei allein steht.
struct TwinDay: Sendable, Equatable, Identifiable {
    var id: Date { date }
    let date: Date
    let hrv: Double?
    let restingHR: Double?
    let sleepHours: Double?
    /// Erholungswert am Folgetag (0 bis 100), falls bekannt.
    var nextDayRecovery: Double?
    /// Was an dem Tag gemacht wurde (zum Beispiel „Beine“, „Spaziergang“).
    var tags: [String] = []
}

/// „Tag-Zwilling“: sucht in der eigenen Historie den Tag, der dem heutigen Morgen am ähnlichsten war,
/// und zeigt, was danach kam. Nächster-Nachbar-Suche über HRV, Ruhepuls und Schlafdauer.
enum DayTwinFinder {
    struct Treffer: Sendable, Equatable {
        let tag: TwinDay
        /// 0 bis 100, 100 = identisch.
        let aehnlichkeit: Int
        let abstand: Double
    }

    static let mindestHistorie = 14

    /// Die `k` ähnlichsten Tage vor `heute`. Leer, wenn die Historie zu kurz ist oder Werte fehlen.
    static func finde(heute: TwinDay, historie: [TwinDay], k: Int = 3) -> [Treffer] {
        let kandidaten = historie.filter { $0.date < heute.date && merkmale($0) != nil }
        guard kandidaten.count >= mindestHistorie, let ziel = merkmale(heute), k > 0 else { return [] }
        let alle = kandidaten.compactMap(merkmale)
        let sd = (0..<3).map { i in max(streuung(alle.map { $0[i] }), 0.0001) }
        return kandidaten
            .map { tag -> Treffer in
                let m = merkmale(tag)!
                let d = sqrt((0..<3).map { i in pow((m[i] - ziel[i]) / sd[i], 2) }.reduce(0, +))
                return Treffer(tag: tag, aehnlichkeit: Int((100 / (1 + d)).rounded()), abstand: d)
            }
            .sorted { $0.abstand < $1.abstand }
            .prefix(k)
            .map { $0 }
    }

    /// Mittlere Erholung am Folgetag über die Treffer, `nil` wenn keiner einen Wert hat.
    static func erwarteteErholung(_ t: [Treffer]) -> Double? {
        let w = t.compactMap(\.tag.nextDayRecovery)
        return w.isEmpty ? nil : w.reduce(0, +) / Double(w.count)
    }

    /// Tags, die bei den Treffern mit der besten Folgeerholung vorkamen (bester zuerst).
    static func empfehlung(_ t: [Treffer]) -> [String] {
        t.filter { $0.tag.nextDayRecovery != nil }
            .sorted { ($0.tag.nextDayRecovery ?? 0) > ($1.tag.nextDayRecovery ?? 0) }
            .flatMap(\.tag.tags)
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    private static func merkmale(_ d: TwinDay) -> [Double]? {
        guard let h = d.hrv, let r = d.restingHR, let s = d.sleepHours else { return nil }
        return [h, r, s]
    }

    private static func streuung(_ v: [Double]) -> Double {
        guard v.count > 1 else { return 0 }
        let m = v.reduce(0, +) / Double(v.count)
        return sqrt(v.map { pow($0 - m, 2) }.reduce(0, +) / Double(v.count - 1))
    }
}

/// Glas-Karte für den besten Zwilling.
struct DayTwinCard: View {
    let treffer: [DayTwinFinder.Treffer]

    var body: some View {
        if let best = treffer.first {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Dein Tag-Zwilling", systemImage: "person.2.fill").font(.headline)
                    Spacer()
                    Text("\(best.aehnlichkeit) %").font(.headline.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text("Am \(best.tag.date.formatted(.dateTime.day().month(.wide))) warst du fast gleich drauf: HRV \(Int(best.tag.hrv ?? 0)), Ruhepuls \(Int(best.tag.restingHR ?? 0)), Schlaf \(String(format: "%.1f", best.tag.sleepHours ?? 0)) h.")
                    .font(.subheadline)
                if let e = DayTwinFinder.erwarteteErholung(treffer) {
                    Text("Danach lag deine Erholung im Schnitt bei \(Int(e.rounded())).").font(.subheadline.bold())
                }
                let tipps = DayTwinFinder.empfehlung(treffer).prefix(3)
                if !tipps.isEmpty {
                    Text("Das lief an den besten Tagen: \(tipps.joined(separator: ", ")).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .accessibilityElement(children: .combine)
        }
    }
}
