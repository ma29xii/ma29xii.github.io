import SwiftUI

/// Tageswerte für den Zeitkapsel-Vergleich. Eigener Typ, damit die Datei allein steht.
struct CapsuleDay: Sendable, Equatable {
    let date: Date
    var weightKg: Double?
    var restingHR: Double?
    var hrv: Double?
}

/// „Heute vor 1 Monat / 3 Monaten / 1 Jahr“: stellt den heutigen Stand dem gleichen Tag früher gegenüber.
enum TimeCapsule {
    struct Zeile: Sendable, Equatable, Identifiable {
        var id: String { vergleich + name }
        let vergleich: String
        let name: String
        let damals: Double
        let heute: Double
        let einheit: String
        /// Positiv = besser (Gewicht zählt neutral).
        let besser: Bool?
        var diff: Double { heute - damals }
    }

    /// Abstände in Tagen und Namen.
    static let spruenge: [(tage: Int, name: String)] = [(30, "vor 1 Monat"), (91, "vor 3 Monaten"), (365, "vor 1 Jahr")]

    /// Findet je Sprung den Tag mit Werten, der höchstens `toleranz` Tage vom Zieldatum entfernt ist.
    static func zeilen(heute: CapsuleDay, historie: [CapsuleDay], toleranz: Int = 3, calendar: Calendar = .current) -> [Zeile] {
        var out: [Zeile] = []
        for s in spruenge {
            guard let ziel = calendar.date(byAdding: .day, value: -s.tage, to: heute.date) else { continue }
            let nah = historie
                .filter { abs(calendar.dateComponents([.day], from: ziel, to: $0.date).day ?? .max) <= toleranz }
                .min { abs($0.date.timeIntervalSince(ziel)) < abs($1.date.timeIntervalSince(ziel)) }
            guard let alt = nah else { continue }
            if let a = alt.restingHR, let h = heute.restingHR {
                out.append(Zeile(vergleich: s.name, name: "Ruhepuls", damals: a, heute: h, einheit: "bpm", besser: h < a))
            }
            if let a = alt.hrv, let h = heute.hrv {
                out.append(Zeile(vergleich: s.name, name: "HRV", damals: a, heute: h, einheit: "ms", besser: h > a))
            }
            if let a = alt.weightKg, let h = heute.weightKg {
                out.append(Zeile(vergleich: s.name, name: "Gewicht", damals: a, heute: h, einheit: "kg", besser: nil))
            }
        }
        return out
    }
}

struct TimeCapsuleCard: View {
    let zeilen: [TimeCapsule.Zeile]

    var body: some View {
        if !zeilen.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Zeitkapsel", systemImage: "clock.arrow.circlepath").font(.headline)
                ForEach(zeilen) { z in
                    HStack {
                        Text("\(z.name), \(z.vergleich)").font(.subheadline)
                        Spacer()
                        Text(String(format: "%+.1f %@", z.diff, z.einheit))
                            .font(.subheadline.monospacedDigit().bold())
                            .foregroundStyle(z.besser == nil ? Color.secondary : (z.besser! ? Color.green : Color.orange))
                    }
                }
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .accessibilityElement(children: .combine)
        }
    }
}
