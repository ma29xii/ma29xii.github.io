import SwiftUI

/// Ein Tag mit dem, was getan wurde, und dem Ergebnis am Folgetag (zum Beispiel HRV oder Schlafwert).
struct HelpDay: Sendable, Equatable {
    let date: Date
    var tags: Set<String>
    var outcome: Double?
}

/// „Was hat wirklich geholfen?“ Ehrlicher Vergleich: Tage mit Tag gegen Tage ohne Tag, Welch-t.
/// Sagt auch „unklar“ und „zu wenig Daten“. Das ist ein Hinweis aus eigenen Daten, kein Beweis.
enum HelpAnalysis {
    enum Urteil: String, Sendable { case hilft, schadet, unklar, zuWenig }

    struct Befund: Sendable, Equatable, Identifiable {
        var id: String { tag }
        let tag: String
        let mit: Int
        let ohne: Int
        let mittelMit: Double
        let mittelOhne: Double
        let t: Double
        let urteil: Urteil
        var differenz: Double { mittelMit - mittelOhne }
    }

    /// Mindestens so viele Tage je Gruppe (mit und ohne). Aufeinanderfolgende Tage sind nicht unabhängig, darum nicht weniger.
    static let mindestTage = 10
    /// Mindestgröße des Unterschieds in Standardabweichungen (gegen winzige, aber „signifikante“ Effekte).
    static let mindestEffekt = 0.5

    /// Schwelle für |t|: 2,6 bei einem Tag, mehr bei vielen Tags (gegen Zufallstreffer), höchstens 3,5.
    static func schwelle(anzahlTags: Int) -> Double { min(3.5, 2.6 + 0.25 * Double(max(0, anzahlTags - 1))) }

    /// `hoeherIstBesser`: true bei HRV und Schlaf, false bei Ruhepuls.
    static func auswerten(tage: [HelpDay], hoeherIstBesser: Bool = true) -> [Befund] {
        let mitWert = tage.filter { $0.outcome != nil }
        let alleTags = Set(mitWert.flatMap(\.tags)).sorted()
        let grenze = schwelle(anzahlTags: alleTags.count)
        let befunde = alleTags.map { tag -> Befund in
            let a = mitWert.filter { $0.tags.contains(tag) }.compactMap(\.outcome)
            let b = mitWert.filter { !$0.tags.contains(tag) }.compactMap(\.outcome)
            guard a.count >= mindestTage, b.count >= mindestTage else {
                return Befund(tag: tag, mit: a.count, ohne: b.count, mittelMit: mittel(a), mittelOhne: mittel(b), t: 0, urteil: .zuWenig)
            }
            let se = sqrt(varianz(a) / Double(a.count) + varianz(b) / Double(b.count))
            let diff = mittel(a) - mittel(b)
            // Ohne Streuung (identische Werte) ist kein Urteil möglich: „unklar“, nicht „hilft“.
            guard se >= 1e-9 else {
                return Befund(tag: tag, mit: a.count, ohne: b.count, mittelMit: mittel(a), mittelOhne: mittel(b), t: 0, urteil: .unklar)
            }
            let t = diff / se
            let gepoolt = sqrt((varianz(a) + varianz(b)) / 2)
            let effekt = gepoolt < 1e-9 ? 0 : abs(diff) / gepoolt
            let urteil: Urteil
            if abs(t) < grenze || effekt < mindestEffekt { urteil = .unklar }
            else if (t > 0) == hoeherIstBesser { urteil = .hilft }
            else { urteil = .schadet }
            return Befund(tag: tag, mit: a.count, ohne: b.count, mittelMit: mittel(a), mittelOhne: mittel(b), t: t, urteil: urteil)
        }
        // Klare Befunde zuerst (nach |t|), dann unklare, dann „zu wenig“.
        func rang(_ u: Urteil) -> Int { u == .zuWenig ? 2 : (u == .unklar ? 1 : 0) }
        return befunde.sorted { (rang($0.urteil), -abs($0.t)) < (rang($1.urteil), -abs($1.t)) }
    }

    private static func mittel(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) }

    /// Stichprobenvarianz (n − 1).
    private static func varianz(_ v: [Double]) -> Double {
        guard v.count > 1 else { return 0 }
        let m = mittel(v)
        return v.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(v.count - 1)
    }
}

struct HelpAnalysisCard: View {
    let befunde: [HelpAnalysis.Befund]
    var einheit: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Was könnte geholfen haben?", systemImage: "checkmark.seal.fill").font(.headline)
            ForEach(befunde.prefix(5)) { b in
                HStack(spacing: 10) {
                    Image(systemName: symbol(b.urteil)).foregroundStyle(farbe(b.urteil)).frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(b.tag).font(.subheadline.bold())
                        Text(zeile(b)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
            Text("Aus deinen eigenen Tagen. Ein Hinweis, kein Beweis.").font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    private func symbol(_ u: HelpAnalysis.Urteil) -> String {
        switch u {
        case .hilft: "arrow.up.circle.fill"
        case .schadet: "arrow.down.circle.fill"
        case .unklar: "questionmark.circle"
        case .zuWenig: "hourglass"
        }
    }
    private func farbe(_ u: HelpAnalysis.Urteil) -> Color {
        switch u {
        case .hilft: .green
        case .schadet: .orange
        case .unklar, .zuWenig: .secondary
        }
    }
    private func zeile(_ b: HelpAnalysis.Befund) -> String {
        switch b.urteil {
        case .zuWenig: "Noch zu wenig Tage (\(b.mit) mit, \(b.ohne) ohne)."
        case .unklar: "Kein erkennbarer Unterschied (\(b.mit) Tage)."
        case .hilft, .schadet: String(format: "%+.1f %@ gegenüber Tagen ohne (%d Tage).", b.differenz, einheit, b.mit)
        }
    }
}
