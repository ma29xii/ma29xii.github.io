import SwiftUI

/// Ein Tag mit Gesamtwert 0 bis 100 (zum Beispiel Mittel aus Erholung und Schlaf). Eigener Typ.
struct PixelDay: Sendable, Equatable {
    let date: Date
    let score: Double?
}

/// „Jahr in Pixeln“: 53 Wochen als Gitter, jedes Quadrat hat die Farbe des Körper-Wetters dieses Tages.
enum YearPixels {
    struct Zelle: Sendable, Equatable {
        let date: Date
        /// 0 = älteste Woche.
        let spalte: Int
        /// 0 = Montag.
        let zeile: Int
        let score: Double?
    }

    /// Alle Zellen bis einschließlich `ende`. Zeilen: Montag oben. Tage nach `ende` fehlen.
    static func zellen(tage: [PixelDay], ende: Date, wochen: Int = 53, calendar: Calendar) -> [Zelle] {
        let endTag = calendar.startOfDay(for: ende)
        let zeileEnde = (calendar.component(.weekday, from: endTag) + 5) % 7        // Montag = 0
        guard
            let montagEnde = calendar.date(byAdding: .day, value: -zeileEnde, to: endTag),
            let start = calendar.date(byAdding: .day, value: -(wochen - 1) * 7, to: montagEnde)
        else { return [] }
        let werte = Dictionary(tage.map { (calendar.startOfDay(for: $0.date), $0.score) }, uniquingKeysWith: { _, neu in neu })
        var out: [Zelle] = []
        for s in 0..<wochen {
            for z in 0..<7 {
                guard let d = calendar.date(byAdding: .day, value: s * 7 + z, to: start), d <= endTag else { continue }
                out.append(Zelle(date: d, spalte: s, zeile: z, score: werte[d] ?? nil))
            }
        }
        return out
    }

    /// Gleiche Schwellen wie das Körper-Wetter: Wert hoch = klar, Wert niedrig = Gewitter.
    static func wetter(score: Double) -> BodyWeather {
        BodyWeather.make(recovery: score, sleep: score, stress: 100 - score)
    }

    /// Wie viele Tage je Wetter (nur Tage mit Wert).
    static func verteilung(_ zellen: [Zelle]) -> [BodyWeather: Int] {
        zellen.compactMap(\.score).reduce(into: [:]) { $0[wetter(score: $1), default: 0] += 1 }
    }

    /// Welche Zelle liegt unter dem Fingerpunkt? `nil` außerhalb.
    static func zelle(at p: CGPoint, size: CGSize, wochen: Int = 53) -> (spalte: Int, zeile: Int)? {
        guard size.width > 0, size.height > 0, p.x >= 0, p.y >= 0, p.x < size.width, p.y < size.height else { return nil }
        return (Int(p.x / (size.width / CGFloat(wochen))), Int(p.y / (size.height / 7)))
    }

    /// Fünf Stufen nach Quantilen der eigenen Werte (Gewitter-Wetter wäre bei Mittelwerten praktisch nie zu sehen).
    /// Liefert die vier Schnittpunkte; leer unter 5 Werten.
    static func schwellen(_ zellen: [Zelle]) -> [Double] {
        let werte = zellen.compactMap(\.score).sorted()
        guard werte.count >= 5 else { return [] }
        return [0.2, 0.4, 0.6, 0.8].map { p in werte[min(werte.count - 1, Int(Double(werte.count) * p))] }
    }

    /// 0 (niedrigste Stufe) bis 4; `nil` ohne Wert oder ohne Schwellen.
    static func stufe(_ score: Double?, schwellen: [Double]) -> Int? {
        guard let score, schwellen.count == 4 else { return nil }
        return schwellen.filter { score >= $0 }.count
    }

    static let stufenNamen = ["sehr niedrig", "niedrig", "mittel", "hoch", "sehr hoch"]

    /// Eine Zeile je Monat für VoiceOver: Monat, Tage mit Wert, Mittel.
    struct Monat: Sendable, Equatable, Identifiable {
        let start: Date
        let tageMitWert: Int
        let mittel: Double?
        var id: Date { start }
    }

    static func monate(_ zellen: [Zelle], calendar: Calendar) -> [Monat] {
        let gruppen = Dictionary(grouping: zellen) { calendar.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
        return gruppen.keys.sorted().map { start in
            let werte = (gruppen[start] ?? []).compactMap(\.score)
            return Monat(start: start, tageMitWert: werte.count,
                         mittel: werte.isEmpty ? nil : werte.reduce(0, +) / Double(werte.count))
        }
    }

    /// Eine Farbfamilie in fünf Helligkeiten: auch ohne Farbsehen unterscheidbar (Helligkeit statt Farbton).
    static func farbe(stufe: Int?) -> Color {
        guard let stufe else { return Theme.textQuaternary.opacity(0.35) }
        return Theme.accent.opacity(0.18 + 0.82 * Double(stufe) / 4)
    }

    static func farbe(_ w: BodyWeather?) -> Color {
        switch w {
        case .klar: .cyan
        case .heiter: .teal
        case .wolkig: .gray
        case .neblig: .gray.opacity(0.45)
        case .gewitter: .purple
        case nil: .secondary.opacity(0.12)
        }
    }
}

struct YearPixelsCard: View {
    let zellen: [YearPixels.Zelle]
    var wochen: Int = 53
    @State private var gewaehlt: YearPixels.Zelle?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Dein Jahr", systemImage: "square.grid.3x3.fill").font(.headline)
            Canvas { ctx, size in
                let cw = size.width / CGFloat(wochen), ch = size.height / 7
                for z in zellen {
                    let rect = CGRect(x: CGFloat(z.spalte) * cw + 1, y: CGFloat(z.zeile) * ch + 1, width: cw - 2, height: ch - 2)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(YearPixels.farbe(z.score.map(YearPixels.wetter))))
                }
                if let g = gewaehlt {
                    let rect = CGRect(x: CGFloat(g.spalte) * cw, y: CGFloat(g.zeile) * ch, width: cw, height: ch)
                    ctx.stroke(Path(roundedRect: rect, cornerRadius: 2), with: .color(.primary), lineWidth: 1.5)
                }
            }
            .aspectRatio(CGFloat(wochen) / 7, contentMode: .fit)
            .overlay { GeometryReader { geo in
                Color.clear.contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { p in
                        guard let c = YearPixels.zelle(at: p, size: geo.size, wochen: wochen) else { return }
                        withAnimation(.snappy) { gewaehlt = zellen.first { $0.spalte == c.spalte && $0.zeile == c.zeile } }
                    }
            } }
            .sensoryFeedback(.selection, trigger: gewaehlt?.date)

            Group {
                if let g = gewaehlt {
                    let w = g.score.map(YearPixels.wetter)
                    Text("\(g.date.formatted(.dateTime.weekday(.wide).day().month(.wide))): \(w?.titel ?? "keine Daten")")
                } else {
                    Text("Tippe auf einen Tag.").foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dein Jahr in Pixeln: \(YearPixels.verteilung(zellen).map { "\($0.value) Tage \($0.key.titel)" }.sorted().joined(separator: ", "))")
    }
}
