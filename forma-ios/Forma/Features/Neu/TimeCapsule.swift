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

    /// Mindestens so viele Messtage im Fenster, sonst gibt es für den Wert keine Zeile.
    static let mindestWerte = 3
    /// Ruhepuls und HRV schwanken von Tag zu Tag stark: erst eine Änderung ab diesen Schwellen gilt als besser oder schlechter.
    static let schwelleRuhepuls = 2.0
    static let schwelleHRVAnteil = 0.10

    /// Vergleicht das 7-Tage-Mittel bis heute mit dem 7-Tage-Mittel um das Zieldatum (± 3 Tage). Einzeltage wären Rauschen.
    static func zeilen(heute: CapsuleDay, historie: [CapsuleDay], calendar: Calendar = .current) -> [Zeile] {
        func mittel(_ tage: [CapsuleDay], _ wert: KeyPath<CapsuleDay, Double?>, von: Date, bis: Date) -> Double? {
            let werte = tage.filter { $0.date >= von && $0.date <= bis }.compactMap { $0[keyPath: wert] }
            return werte.count >= mindestWerte ? werte.reduce(0, +) / Double(werte.count) : nil
        }
        let alle = historie + [heute]
        guard let jetztVon = calendar.date(byAdding: .day, value: -6, to: heute.date) else { return [] }
        var out: [Zeile] = []
        for s in spruenge {
            guard let ziel = calendar.date(byAdding: .day, value: -s.tage, to: heute.date),
                  let von = calendar.date(byAdding: .day, value: -3, to: ziel),
                  let bis = calendar.date(byAdding: .day, value: 4, to: ziel) else { continue }   // bis exklusive Folgetag-Beginn
            func damals(_ wert: KeyPath<CapsuleDay, Double?>) -> Double? { mittel(historie, wert, von: von, bis: bis.addingTimeInterval(-1)) }
            func jetzt(_ wert: KeyPath<CapsuleDay, Double?>) -> Double? { mittel(alle, wert, von: jetztVon, bis: heute.date.addingTimeInterval(86_399)) }
            if let a = damals(\.restingHR), let h = jetzt(\.restingHR) {
                let besser: Bool? = abs(h - a) >= schwelleRuhepuls ? h < a : nil
                out.append(Zeile(vergleich: s.name, name: "Ruhepuls", damals: a, heute: h, einheit: "bpm", besser: besser))
            }
            if let a = damals(\.hrv), let h = jetzt(\.hrv) {
                let besser: Bool? = a > 0 && abs(h - a) / a >= schwelleHRVAnteil ? h > a : nil
                out.append(Zeile(vergleich: s.name, name: "HRV", damals: a, heute: h, einheit: "ms", besser: besser))
            }
            if let a = damals(\.weightKg), let h = jetzt(\.weightKg) {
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
