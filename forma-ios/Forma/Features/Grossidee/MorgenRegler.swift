import Foundation

/// Morgen-Regler: lernende Was-wäre-wenn-Rechnung für die Erholung am nächsten Morgen.
/// Reine Logik, keine Abhängigkeit von UI oder Speicher. Beobachtung aus eigenen Daten, keine Kausalität.

/// Die vier Stellschrauben des Abends.
struct ReglerFaktoren: Sendable, Equatable {
    /// Geplante Schlafdauer in Stunden (wird zum Rechnen auf 4 bis 10 begrenzt).
    var schlafStunden: Double
    /// Belastung des Tages, Strain 0 bis 100.
    var belastung: Double
    /// Standardgetränke (je 14 g Alkohol).
    var drinks: Double
    /// Koffein ab 15 Uhr.
    var spaetKoffein: Bool

    static let schlafGrenzen: ClosedRange<Double> = 4...10

    /// Merkmalsvektor in den Einheiten der Gewichte: Stunden, Strain/10, Drinks, 0/1.
    var vektor: [Double] {
        let h = schlafStunden.isFinite ? min(max(schlafStunden, 4), 10) : 7.5
        let b = belastung.isFinite ? min(max(belastung, 0), 100) : 30
        let d = drinks.isFinite ? min(max(drinks, 0), 20) : 0
        return [h, b / 10, d, spaetKoffein ? 1 : 0]
    }
}

/// Ein Lernbeispiel: Abend-Faktoren von Tag D und die Erholung am Morgen danach.
struct ReglerLernpaar: Sendable, Equatable {
    let tag: Date
    let faktoren: ReglerFaktoren
    /// Erholung (1 bis 99) am Morgen nach der Nacht.
    let erholung: Double
}

struct ReglerPrognose: Sendable, Equatable {
    let wert: Int
    /// Untere und obere Grenze der Spanne.
    let von: Int
    let bis: Int
}

/// Eine Änderung mit ihrer Wirkung.
struct ReglerHebel: Sendable, Equatable, Identifiable {
    enum Art: String, Sendable { case schlaf, belastung, alkohol, koffein }
    let art: Art
    let titel: String
    /// Punkte Erholung, die der Schritt bringt (gerundet auf 0,1).
    let gewinn: Double
    let danach: ReglerFaktoren
    var id: String { art.rawValue }
}

struct ReglerZiel: Sendable, Equatable {
    let schritte: [ReglerHebel]
    let erreicht: Bool
    let ergebnis: ReglerPrognose
}

struct ReglerModell: Sendable, Equatable {
    /// Punkte je Einheit: Stunde Schlaf, 10 Strain, Drink, spätes Koffein.
    let gewichte: [Double]
    /// Mittlere Merkmale der Lernpaare (Bezugspunkt der Prognose).
    let mittelwerte: [Double]
    /// Mittlere Erholung der Lernpaare.
    let grundlinie: Double
    /// Reststreuung der Lernpaare in Punkten (Freiheitsgrade n − k − 1).
    let streuung: Double
    let anzahl: Int
    /// Anteil eigener Daten je Faktor (0 bis 1): `Σc² / (Σc² + λ)`. Ein selten vorkommender Faktor bleibt nahe beim Vorwissen.
    let anteile: [Double]

    /// HEURISTIK, keine Studienwerte: Richtwerte, solange wenig eigene Daten da sind (Schlaf, Belastung, Alkohol, Koffein).
    static let vorwissen: [Double] = [3.5, -1.0, -4.0, -3.0]
    static let typischeMerkmale: [Double] = [7.5, 3.0, 0.0, 0.0]
    static let standardGrundlinie = 60.0
    /// Gewicht des Vorwissens in „Pseudo-Tagen“.
    static let lambda = 8.0
    static let mindestPaare = 14

    /// Vorzeichen, die physiologisch Sinn ergeben: Schlaf hilft, Belastung, Alkohol und spätes Koffein kosten Erholung.
    /// Ein Zufallstreffer mit falschem Vorzeichen wird auf 0 geklemmt (kein erkennbarer Zusammenhang).
    private static func geklemmt(_ beta: [Double]) -> [Double] {
        [max(0, beta[0]), min(0, beta[1]), min(0, beta[2]), min(0, beta[3])]
    }

    /// Mittlerer Anteil, den deine Daten an den Gewichten haben (0 bis 1).
    var eigenerAnteil: Double { anteile.isEmpty ? 0 : anteile.reduce(0, +) / Double(anteile.count) }
    var istSchaetzung: Bool { anzahl < Self.mindestPaare }

    static let leer = ReglerModell(gewichte: vorwissen, mittelwerte: typischeMerkmale,
                                   grundlinie: standardGrundlinie, streuung: 10, anzahl: 0,
                                   anteile: [Double](repeating: 0, count: vorwissen.count))

    /// Ridge-Regression zum Vorwissen: (XᵀX + λI) β = Xᵀy + λ β₀ auf zentrierten Werten.
    static func lerne(_ paare: [ReglerLernpaar]) -> ReglerModell {
        let sauber = paare.filter { $0.erholung.isFinite }
        let n = sauber.count
        guard n > 0 else { return .leer }
        let k = vorwissen.count
        let xs = sauber.map { $0.faktoren.vektor }
        let ys = sauber.map(\.erholung)
        let mx = (0..<k).map { j in xs.map { $0[j] }.reduce(0, +) / Double(n) }
        let my = ys.reduce(0, +) / Double(n)

        var a = [[Double]](repeating: [Double](repeating: 0, count: k), count: k)
        var b = [Double](repeating: 0, count: k)
        for (x, y) in zip(xs, ys) {
            let c = (0..<k).map { x[$0] - mx[$0] }
            for i in 0..<k {
                b[i] += c[i] * (y - my)
                for j in 0..<k { a[i][j] += c[i] * c[j] }
            }
        }
        for i in 0..<k {
            a[i][i] += lambda
            b[i] += lambda * vorwissen[i]
        }
        let beta = geklemmt(loese(a, b) ?? vorwissen)
        // Information je Faktor: Σc² (Streuung des Faktors in den Lerntagen) gegen das Gewicht des Vorwissens.
        let anteile = (0..<k).map { i in a[i][i] - lambda }.map { $0 / ($0 + lambda) }

        var rest = 0.0
        for (x, y) in zip(xs, ys) {
            let fit = my + (0..<k).reduce(0.0) { $0 + beta[$1] * (x[$1] - mx[$1]) }
            rest += (y - fit) * (y - fit)
        }
        // n − k − 1 Freiheitsgrade (vier Faktoren plus Grundlinie), sonst ist die Streuung zu klein.
        let sd = n > k + 3 ? (rest / Double(n - k - 1)).squareRoot() : 10
        return ReglerModell(gewichte: beta, mittelwerte: mx, grundlinie: my, streuung: sd, anzahl: n, anteile: anteile)
    }

    /// z-Wert für einen 80-%-Bereich.
    static let z80 = 1.28

    /// Prognose der Erholung für einen Abend. `von` bis `bis` ist ein 80-%-Bereich.
    func prognose(_ f: ReglerFaktoren) -> ReglerPrognose {
        let roh = rohwert(f)
        let mitte = Int(min(max(roh, 1), 99).rounded())
        let halb = Self.z80 * max(4, streuung) * (1 + (1 - eigenerAnteil) * 0.5)
        let von = Int(min(max(roh - halb, 1), 99).rounded())
        let bis = Int(min(max(roh + halb, 1), 99).rounded())
        return ReglerPrognose(wert: mitte, von: von, bis: bis)
    }

    func rohwert(_ f: ReglerFaktoren) -> Double {
        let x = f.vektor
        return grundlinie + (0..<gewichte.count).reduce(0.0) { $0 + gewichte[$1] * (x[$1] - mittelwerte[$1]) }
    }

    // MARK: Hebel

    /// Jeder sinnvolle Schritt einzeln: Schlaf +1 h, Belastung −20, ein Drink weniger, kein spätes Koffein.
    /// Nur Schritte mit mindestens 0,5 Punkten Gewinn, größter zuerst.
    func hebel(_ f: ReglerFaktoren) -> [ReglerHebel] {
        var liste: [ReglerHebel] = []
        let basis = rohwert(f)
        func fuege(_ art: ReglerHebel.Art, _ titel: String, _ g: ReglerFaktoren) {
            let gewinn = ((rohwert(g) - basis) * 10).rounded() / 10
            if gewinn >= 0.5 { liste.append(ReglerHebel(art: art, titel: titel, gewinn: gewinn, danach: g)) }
        }
        if f.schlafStunden < 10 {
            var g = f; g.schlafStunden = min(10, f.schlafStunden + 1)
            fuege(.schlaf, "Eine Stunde mehr Schlaf", g)
        }
        if f.belastung >= 10 {
            var g = f; g.belastung = max(0, f.belastung - 20)
            fuege(.belastung, "Heute lockerer", g)
        }
        if f.drinks >= 1 {
            var g = f; g.drinks = f.drinks - 1
            fuege(.alkohol, "Ein Getränk weniger", g)
        }
        if f.spaetKoffein {
            var g = f; g.spaetKoffein = false
            fuege(.koffein, "Kein Koffein nach 15 Uhr", g)
        }
        return liste.sorted { $0.gewinn > $1.gewinn }
    }

    /// Kleinster Verzicht je Punkt zuerst, bis das Ziel erreicht ist oder nichts mehr hilft.
    /// Aufwand (HEURISTIK): Koffein 1, Alkohol 1,5, Schlaf 2, Belastung 3.
    func ziel(_ ziel: Int, von start: ReglerFaktoren) -> ReglerZiel {
        func aufwand(_ a: ReglerHebel.Art) -> Double {
            switch a {
            case .koffein: return 1
            case .alkohol: return 1.5
            case .schlaf: return 2
            case .belastung: return 3
            }
        }
        var aktuell = start
        var schritte: [ReglerHebel] = []
        while prognose(aktuell).wert < ziel, schritte.count < 24 {
            guard let best = hebel(aktuell).max(by: { $0.gewinn / aufwand($0.art) < $1.gewinn / aufwand($1.art) }) else { break }
            schritte.append(best)
            aktuell = best.danach
        }
        let ergebnis = prognose(aktuell)
        return ReglerZiel(schritte: schritte, erreicht: ergebnis.wert >= ziel, ergebnis: ergebnis)
    }

    /// Empfohlener Belastungsbereich für morgen (gleiche Stufen wie `ScoreEngine.target`).
    static func belastungsbereich(erholung: Int) -> ClosedRange<Int> {
        if erholung >= 67 { return 35...55 }
        if erholung >= 34 { return 25...40 }
        return 10...25
    }

    // MARK: Lineare Algebra

    /// Gauß mit Spaltenpivot; `nil` bei (fast) singulärer Matrix.
    static func loese(_ matrix: [[Double]], _ rechts: [Double]) -> [Double]? {
        let n = rechts.count
        guard matrix.count == n, matrix.allSatisfy({ $0.count == n }) else { return nil }
        var m = matrix, r = rechts
        for s in 0..<n {
            guard let p = (s..<n).max(by: { abs(m[$0][s]) < abs(m[$1][s]) }), abs(m[p][s]) > 1e-9 else { return nil }
            m.swapAt(s, p); r.swapAt(s, p)
            for z in (s + 1)..<n {
                let f = m[z][s] / m[s][s]
                for c in s..<n { m[z][c] -= f * m[s][c] }
                r[z] -= f * r[s]
            }
        }
        var x = [Double](repeating: 0, count: n)
        for i in stride(from: n - 1, through: 0, by: -1) {
            let rest = ((i + 1)..<n).reduce(0.0) { $0 + m[i][$1] * x[$1] }
            x[i] = (r[i] - rest) / m[i][i]
        }
        return x.allSatisfy(\.isFinite) ? x : nil
    }
}
