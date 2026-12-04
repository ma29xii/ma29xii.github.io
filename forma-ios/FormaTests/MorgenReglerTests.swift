import XCTest
@testable import Forma

final class MorgenReglerTests: XCTestCase {
    private let basis = ReglerFaktoren(schlafStunden: 7.5, belastung: 30, drinks: 0, spaetKoffein: false)

    /// Erzeugt Lernpaare mit bekannter Wahrheit: 5 Punkte pro Stunde Schlaf, −6 pro Drink.
    private func paare(_ n: Int) -> [ReglerLernpaar] {
        (0..<n).map { i in
            let f = ReglerFaktoren(schlafStunden: 6 + Double(i % 4), belastung: Double((i * 7) % 60),
                                   drinks: Double(i % 3), spaetKoffein: i % 5 == 0)
            let y = 40 + 5 * (f.schlafStunden - 6) - 6 * f.drinks - 0.5 * (f.belastung / 10)
            return ReglerLernpaar(tag: Date(timeIntervalSince1970: Double(i) * 86_400), faktoren: f, erholung: y)
        }
    }

    func testNoDataUsesPriorsAndSaysSo() {
        let m = ReglerModell.lerne([])
        XCTAssertEqual(m.gewichte, ReglerModell.vorwissen)
        XCTAssertEqual(m.anzahl, 0)
        XCTAssertTrue(m.istSchaetzung)
        XCTAssertEqual(m.eigenerAnteil, 0)
    }

    func testLearnsOwnWeightsWithEnoughData() {
        let m = ReglerModell.lerne(paare(60))
        XCTAssertGreaterThan(m.gewichte[0], 4.0)           // Schlaf: Richtung eigene 5, nicht Vorwissen 3,5
        XCTAssertLessThan(m.gewichte[2], -5.0)             // Alkohol: Richtung −6
        XCTAssertFalse(m.istSchaetzung)
        XCTAssertGreaterThan(m.eigenerAnteil, 0.6)
    }

    func testFewDaysStayCloseToPriors() {
        // Nur Schlaf variiert (6, 7, 8 h), eigene Wahrheit 5 Punkte/h: Ergebnis liegt zwischen Vorwissen und Wahrheit.
        let p = (0..<3).map { i -> ReglerLernpaar in
            var f = basis; f.schlafStunden = 6 + Double(i)
            return ReglerLernpaar(tag: Date(timeIntervalSince1970: Double(i) * 86_400), faktoren: f, erholung: 40 + 5 * Double(i))
        }
        let m = ReglerModell.lerne(p)
        XCTAssertEqual(m.gewichte[0], 3.8, accuracy: 0.01)
        XCTAssertEqual(m.gewichte[2], ReglerModell.vorwissen[2], accuracy: 1e-9)
        XCTAssertTrue(m.istSchaetzung)
    }

    func testSignsAreClampedAndSharesArePerFactor() {
        // Wahrheit mit falschem Vorzeichen: Alkohol „hilft“, Belastung „hilft“. Das Modell darf das nicht übernehmen.
        let p = (0..<60).map { i -> ReglerLernpaar in
            let f = ReglerFaktoren(schlafStunden: 6 + Double(i % 4), belastung: Double((i * 7) % 60),
                                   drinks: Double(i % 3), spaetKoffein: i % 5 == 0)
            return ReglerLernpaar(tag: Date(timeIntervalSince1970: Double(i) * 86_400), faktoren: f,
                                  erholung: 40 + 5 * (f.schlafStunden - 6) + 4 * f.drinks + 2 * (f.belastung / 10))
        }
        let m = ReglerModell.lerne(p)
        XCTAssertGreaterThanOrEqual(m.gewichte[0], 0)
        XCTAssertLessThanOrEqual(m.gewichte[1], 0)
        XCTAssertLessThanOrEqual(m.gewichte[2], 0)
        XCTAssertLessThanOrEqual(m.gewichte[3], 0)
        XCTAssertEqual(m.anteile.count, 4)
        // Spätes Koffein an 12 von 60 Tagen trägt weniger eigene Information als der Schlaf.
        XCTAssertLessThan(m.anteile[3], m.anteile[0])
    }

    func testRareFactorKeepsLowShare() {
        // Alkohol an nur 3 von 60 Tagen: der Anteil eigener Daten bleibt klein, nicht n / (n + λ) = 88 %.
        let p = (0..<60).map { i -> ReglerLernpaar in
            let f = ReglerFaktoren(schlafStunden: 6 + Double(i % 4), belastung: Double((i * 7) % 60),
                                   drinks: i < 3 ? 1 : 0, spaetKoffein: false)
            return ReglerLernpaar(tag: Date(timeIntervalSince1970: Double(i) * 86_400), faktoren: f, erholung: 50 + Double(i % 7))
        }
        let m = ReglerModell.lerne(p)
        XCTAssertLessThan(m.anteile[2], 0.3)
    }

    func testRangeIsEightyPercentAndWiderThanOneSigma() {
        let m = ReglerModell(gewichte: ReglerModell.vorwissen, mittelwerte: ReglerModell.typischeMerkmale,
                             grundlinie: 60, streuung: 10, anzahl: 100, anteile: [1, 1, 1, 1])
        let p = m.prognose(basis)
        // 1,28 · 10 = 12,8 um den Rohwert.
        XCTAssertEqual(Double(p.bis - p.von), 2 * 12.8, accuracy: 1.5)
    }

    func testNonFiniteReturnsAreIgnored() {
        var p = paare(20)
        p.append(ReglerLernpaar(tag: .now, faktoren: basis, erholung: .nan))
        XCTAssertEqual(ReglerModell.lerne(p).anzahl, 20)
        XCTAssertTrue(ReglerModell.lerne(p).gewichte.allSatisfy(\.isFinite))
    }

    func testMoreSleepAndLessAlcoholRaisePrediction() {
        let m = ReglerModell.lerne(paare(40))
        var besser = basis; besser.schlafStunden = 9
        var schlechter = basis; schlechter.drinks = 3
        XCTAssertGreaterThan(m.prognose(besser).wert, m.prognose(basis).wert)
        XCTAssertLessThan(m.prognose(schlechter).wert, m.prognose(basis).wert)
    }

    func testPredictionIsClampedAndRangeOrdered() {
        let m = ReglerModell.leer
        var extrem = basis; extrem.schlafStunden = 1000; extrem.drinks = 500; extrem.belastung = .infinity
        let p = m.prognose(extrem)
        XCTAssertTrue((1...99).contains(p.wert))
        XCTAssertLessThanOrEqual(p.von, p.wert)
        XCTAssertGreaterThanOrEqual(p.bis, p.wert)
    }

    func testLeversSortedAndOnlyUseful() {
        let m = ReglerModell.leer
        let f = ReglerFaktoren(schlafStunden: 6, belastung: 70, drinks: 2, spaetKoffein: true)
        let h = m.hebel(f)
        XCTAssertEqual(Set(h.map(\.art)), [.schlaf, .belastung, .alkohol, .koffein])
        XCTAssertEqual(h.map(\.gewinn), h.map(\.gewinn).sorted(by: >))
        XCTAssertTrue(h.allSatisfy { $0.gewinn >= 0.5 })
        // Nichts zu holen: kein Hebel.
        let ruhig = ReglerFaktoren(schlafStunden: 10, belastung: 0, drinks: 0, spaetKoffein: false)
        XCTAssertTrue(m.hebel(ruhig).isEmpty)
    }

    func testGoalSolverReachesOrReportsLimit() {
        let m = ReglerModell.leer
        let schlecht = ReglerFaktoren(schlafStunden: 5.5, belastung: 80, drinks: 3, spaetKoffein: true)
        let start = m.prognose(schlecht).wert
        let z = m.ziel(start + 8, von: schlecht)
        XCTAssertTrue(z.erreicht)
        XCTAssertFalse(z.schritte.isEmpty)
        XCTAssertGreaterThanOrEqual(z.ergebnis.wert, start + 8)
        let unmoeglich = m.ziel(200, von: schlecht)
        XCTAssertFalse(unmoeglich.erreicht)
        XCTAssertLessThanOrEqual(unmoeglich.schritte.count, 24)
    }

    func testGoalAlreadyMetNeedsNoSteps() {
        let m = ReglerModell.leer
        XCTAssertTrue(m.ziel(1, von: basis).schritte.isEmpty)
        XCTAssertTrue(m.ziel(1, von: basis).erreicht)
    }

    func testSolverHandlesSingularMatrix() {
        XCTAssertNil(ReglerModell.loese([[0, 0], [0, 0]], [1, 1]))
        let x = ReglerModell.loese([[2, 0], [0, 4]], [2, 8])
        XCTAssertEqual(x?[0] ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(x?[1] ?? 0, 2, accuracy: 1e-9)
    }

    func testStrainBandMatchesScoreEngineTarget() {
        for r in [10, 40, 80] {
            XCTAssertEqual(ReglerModell.belastungsbereich(erholung: r), ScoreEngine.target(recovery: r))
        }
    }

    // MARK: Treffer-Konto

    private func konto() -> ReglerTrefferKonto {
        let d = UserDefaults(suiteName: "MorgenReglerTests-\(UUID().uuidString)")!
        return ReglerTrefferKonto(defaults: d, key: "k")
    }

    func testAccountStoresMatchesAndAverages() {
        let k = konto()
        let cal = Calendar.forma
        let start = cal.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        var echt: [Date: Double] = [:]
        for i in 0..<4 {
            let tag = start.adding(days: i)
            k.speichere(prognose: 70, fuer: tag)
            echt[tag] = 60 + Double(i) * 5   // Abweichungen 10, 5, 0, 5
        }
        XCTAssertNil(ReglerTrefferKonto.mittlereAbweichung(k.laden()), "ohne echte Werte keine Quote")
        let liste = k.gleicheAb(echt: echt)
        let r = ReglerTrefferKonto.mittlereAbweichung(liste)
        XCTAssertEqual(r?.anzahl, 4)
        XCTAssertEqual(r?.punkte ?? 0, 5, accuracy: 1e-9)
    }

    func testPlanIsKeptApartFromForecast() {
        let k = konto()
        let tag = Calendar.forma.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        k.merkePlan(80, prognose: 62, fuer: tag)                  // noch keine Abend-Prognose: Eintrag mit echter Prognose
        XCTAssertEqual(k.laden().first?.prognose, 62)
        XCTAssertEqual(k.laden().first?.plan, 80)
        k.speichere(prognose: 58, fuer: tag)                      // Abend-Prognose überschreibt, der Plan bleibt
        XCTAssertEqual(k.laden().first?.prognose, 58)
        XCTAssertEqual(k.laden().first?.plan, 80)
        let liste = k.gleicheAb(echt: [tag: 60])
        XCTAssertEqual(liste.first?.echt, 60)
    }

    func testStartProjectsDailyStrainBeforeEvening() {
        let cal = Calendar.forma
        let today = cal.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        var heute = DayMetrics(date: today); heute.activeEnergy = 100
        let historie = (1...14).map { i -> DayMetrics in
            var d = DayMetrics(date: today.adding(days: -i)); d.activeEnergy = 1200; return d
        }
        let morgens = cal.date(byAdding: .hour, value: 9, to: today)!
        let abends = cal.date(byAdding: .hour, value: 20, to: today)!
        let frueh = MorgenReglerDaten.start(heute: heute, historie: historie, alkoholGramm: [:], spaetKoffeinTage: [], jetzt: morgens)
        let spaet = MorgenReglerDaten.start(heute: heute, historie: historie, alkoholGramm: [:], spaetKoffeinTage: [], jetzt: abends)
        XCTAssertGreaterThan(frueh.belastung, spaet.belastung)
        XCTAssertEqual(spaet.belastung, Double(ScoreEngine.strain(heute)))
    }

    func testAccountOverwritesSameDayAndNeedsThreeChecks() {
        let k = konto()
        let tag = Calendar.forma.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        k.speichere(prognose: 50, fuer: tag)
        k.speichere(prognose: 72, fuer: tag)
        XCTAssertEqual(k.laden().count, 1)
        XCTAssertEqual(k.laden().first?.prognose, 72)
        let liste = k.gleicheAb(echt: [tag: 70])
        XCTAssertNil(ReglerTrefferKonto.mittlereAbweichung(liste), "unter 3 Prüfungen keine Quote")
    }
}
