import SwiftUI

/// Eine Nacht als Schlafzeitraum. Eigener Typ, damit die Datei allein steht.
struct EnergySleep: Sendable, Equatable {
    let start: Date
    let end: Date
    var dauer: TimeInterval { end.timeIntervalSince(start) }
}

/// Chronotyp, Social Jetlag und Tages-Energiekurve aus den echten Schlafzeiten.
/// Das ist eine Schätzung (Zwei-Prozess-Idee, stark vereinfacht), keine Messung.
enum EnergyCurve {
    struct Chronotyp: Sendable, Equatable {
        /// Mitte des Schlafs an freien Tagen, schlafschuld-korrigiert (MSFsc), Minuten seit Mitternacht.
        let msfscMinuten: Double
        /// Betrag der Differenz Frei- gegen Arbeitstag in Minuten.
        let socialJetlagMinuten: Double
        let typ: Typ
        enum Typ: String, Sendable { case lerche = "Lerche", mittel = "Mitteltyp", eule = "Eule" }
    }

    struct Punkt: Sendable, Equatable {
        /// Stunden seit dem Aufwachen.
        let stunde: Double
        /// 0 bis 1.
        let wert: Double
    }

    struct Fenster: Sendable, Equatable {
        let titel: String
        /// Minuten seit Mitternacht.
        let von: Double
        let bis: Double
    }

    // MARK: Chronotyp

    /// Schlafmitte in Minuten seit Mitternacht des Aufwachtags (kann bei langem Schlaf kleiner als 0 sein: dann +1440).
    static func mitte(_ n: EnergySleep, calendar: Calendar) -> Double {
        let tagStart = calendar.startOfDay(for: n.end)
        let m = n.start.addingTimeInterval(n.dauer / 2).timeIntervalSince(tagStart) / 60
        return m < 0 ? m + 1440 : m
    }

    /// MSFsc nach Roenneberg: Mitte frei, minus halber Mehrschlaf gegenüber dem Wochenschnitt.
    /// Braucht mindestens je 2 Arbeits- und Freitage, sonst `nil`.
    static func chronotyp(nights: [EnergySleep], calendar: Calendar) -> Chronotyp? {
        let frei = nights.filter { istFrei($0.end, calendar) }
        let arbeit = nights.filter { !istFrei($0.end, calendar) }
        guard frei.count >= 2, arbeit.count >= 2 else { return nil }
        let msf = durchschnitt(frei.map { mitte($0, calendar: calendar) })
        let msw = durchschnitt(arbeit.map { mitte($0, calendar: calendar) })
        let sdFrei = durchschnitt(frei.map(\.dauer)) / 3600      // Sekunden → Stunden
        let sdArbeit = durchschnitt(arbeit.map(\.dauer)) / 3600
        let sdWoche = (5 * sdArbeit + 2 * sdFrei) / 7
        let korrektur = sdFrei > sdArbeit ? (sdFrei - sdWoche) / 2 * 60 : 0
        let msfsc = msf - korrektur
        let typ: Chronotyp.Typ = msfsc < 3 * 60 + 30 ? .lerche : (msfsc > 5 * 60 ? .eule : .mittel)
        return Chronotyp(msfscMinuten: msfsc, socialJetlagMinuten: abs(msf - msw), typ: typ)
    }

    private static func istFrei(_ d: Date, _ c: Calendar) -> Bool {
        let w = c.component(.weekday, from: d)   // 1 = Sonntag, 7 = Samstag
        return w == 1 || w == 7
    }

    private static func durchschnitt(_ v: [Double]) -> Double { v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) }

    // MARK: Kurve

    /// Wach-Zustand nach `h` Stunden seit dem Aufwachen, roh (nicht normiert).
    static func roh(_ h: Double, schlafschuldStunden: Double) -> Double {
        let zirkadian = 0.5 * cos(2 * .pi * (h - 11) / 24)              // Abendhoch rund 11 h nach dem Aufwachen
        let mittagstief = -0.35 * exp(-pow(h - 7.5, 2) / (2 * 1.2 * 1.2)) // Tief nach dem Mittag
        let morgenhoch = 0.25 * exp(-pow(h - 3, 2) / (2 * 1.5 * 1.5))    // Vormittagshoch rund 3 h nach dem Aufwachen
        let druck = -0.045 * h                                        // Schlafdruck steigt den Tag über
        let traegheit = -0.6 * exp(-h / 0.5)                            // Schlafträgheit direkt nach dem Wecker
        let schuld = -0.04 * min(max(schlafschuldStunden, 0), 6)        // Schuld senkt alles, Spitzen bleiben zeitgleich
        return zirkadian + mittagstief + morgenhoch + druck + traegheit + schuld
    }

    /// Kurve für 0 bis 16 Stunden nach dem Aufwachen in Viertelstunden-Schritten, auf 0 bis 1 normiert.
    static func kurve(schlafschuldStunden: Double = 0) -> [Punkt] {
        let rohwerte = stride(from: 0.0, through: 16.0, by: 0.25).map { ($0, roh($0, schlafschuldStunden: schlafschuldStunden)) }
        let lo = rohwerte.map(\.1).min() ?? 0
        let hi = rohwerte.map(\.1).max() ?? 1
        let spanne = max(hi - lo, 0.0001)
        return rohwerte.map { Punkt(stunde: $0.0, wert: ($0.1 - lo) / spanne) }
    }

    /// Lokale Hochs (Stunden seit Aufwachen), die mindestens 0,05 über beiden Nachbarn-Tälern liegen.
    static func hochs(_ k: [Punkt]) -> [Double] {
        guard k.count > 2 else { return [] }
        var out: [Double] = []
        for i in 1..<(k.count - 1) where k[i].wert > k[i - 1].wert && k[i].wert >= k[i + 1].wert && k[i].stunde > 1 {
            out.append(k[i].stunde)
        }
        return out
    }

    /// Fenster in Uhrzeit-Minuten für einen Weckzeitpunkt (Minuten seit Mitternacht).
    static func fenster(aufwachenMinuten w: Double, schlafschuldStunden: Double = 0) -> [Fenster] {
        let k = kurve(schlafschuldStunden: schlafschuldStunden)
        let erstes = hochs(k).first ?? 3.5
        func f(_ titel: String, _ von: Double, _ bis: Double) -> Fenster { Fenster(titel: titel, von: w + von * 60, bis: w + bis * 60) }
        return [
            f("Fokus", erstes - 0.75, erstes + 0.75),
            f("Training", 9, 11),           // Körperkern wärmer, Kraft und Reaktion meist am höchsten
            f("Licht dimmen", 13, 14),      // Melatonin setzt etwa 14 h nach dem Aufwachen ein
        ]
    }

    /// „07:30“ aus Minuten seit Mitternacht, über Mitternacht hinaus korrekt.
    static func uhrzeit(_ minuten: Double) -> String {
        let m = Int(minuten.rounded()) % 1440
        let n = m < 0 ? m + 1440 : m
        return String(format: "%02d:%02d", n / 60, n % 60)
    }
}

/// Karte mit Kurve, Jetzt-Marke und Fenstern.
struct EnergyCurveCard: View {
    let aufwachenMinuten: Double
    var schlafschuldStunden: Double = 0
    /// Minuten seit Mitternacht jetzt.
    let jetztMinuten: Double
    var chronotyp: EnergyCurve.Chronotyp?

    var body: some View {
        let punkte = EnergyCurve.kurve(schlafschuldStunden: schlafschuldStunden)
        let fenster = EnergyCurve.fenster(aufwachenMinuten: aufwachenMinuten, schlafschuldStunden: schlafschuldStunden)
        let jetztH = (jetztMinuten - aufwachenMinuten) / 60

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Energie heute").font(.headline)
                Spacer()
                if let c = chronotyp {
                    Text(c.typ.rawValue).font(.caption.bold())
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .glassEffect(.regular, in: .capsule)
                }
            }
            Canvas { ctx, size in
                var pfad = Path()
                for (i, p) in punkte.enumerated() {
                    let pt = CGPoint(x: size.width * p.stunde / 16, y: size.height * (1 - 0.1 - 0.8 * p.wert))
                    i == 0 ? pfad.move(to: pt) : pfad.addLine(to: pt)
                }
                ctx.stroke(pfad, with: .color(.accentColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                if (0...16).contains(jetztH), let nah = punkte.min(by: { abs($0.stunde - jetztH) < abs($1.stunde - jetztH) }) {
                    let c = CGPoint(x: size.width * nah.stunde / 16, y: size.height * (1 - 0.1 - 0.8 * nah.wert))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(.white))
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(.accentColor), lineWidth: 3)
                }
            }
            .frame(height: 110)
            .accessibilityHidden(true)

            ForEach(fenster, id: \.titel) { f in
                HStack {
                    Text(f.titel).font(.subheadline)
                    Spacer()
                    Text("\(EnergyCurve.uhrzeit(f.von)) – \(EnergyCurve.uhrzeit(f.bis))")
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            if let c = chronotyp, c.socialJetlagMinuten >= 30 {
                Text("Social Jetlag: \(Int(c.socialJetlagMinuten.rounded())) Min Unterschied zwischen Wochenende und Woche.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Text("Schätzung aus deinen Schlafzeiten, keine Messung.").font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}
