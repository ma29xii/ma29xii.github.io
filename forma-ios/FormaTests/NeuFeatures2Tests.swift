import XCTest
import UserNotifications
@testable import Forma

/// Tests für Forma/Features/Neu, zweite Welle: Jahr in Pixeln, Zeitrad, Nach-dem-Essen-Gang, Wochen-Story,
/// „Was hat wirklich geholfen?“ und die Bewegungsregeln des Körper-Wetters.
final class NeuFeatures2Tests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    // MARK: Körper-Wetter Bewegung

    func testMotionRules() {
        XCTAssertEqual(BodyWeatherMotion.modus(lowPower: false, reduceMotion: false, reduceTransparency: false), .fliessend)
        XCTAssertEqual(BodyWeatherMotion.modus(lowPower: true, reduceMotion: false, reduceTransparency: false), .statisch)
        XCTAssertEqual(BodyWeatherMotion.modus(lowPower: false, reduceMotion: true, reduceTransparency: false), .statisch)
        XCTAssertEqual(BodyWeatherMotion.modus(lowPower: true, reduceMotion: true, reduceTransparency: true), .aus)
        XCTAssertEqual(BodyWeatherMotion.fps, 10)
    }

    // MARK: Jahr in Pixeln

    func testPixelGridShape() {
        let ende = date(2026, 12, 4)   // Freitag
        let z = YearPixels.zellen(tage: [PixelDay(date: date(2026, 12, 3, 10), score: 90)], ende: ende, calendar: cal)
        XCTAssertEqual(z.count, 52 * 7 + 5)
        XCTAssertEqual(z.last?.date, ende)
        XCTAssertEqual(z.last?.spalte, 52)
        XCTAssertEqual(z.last?.zeile, 4)
        XCTAssertEqual(z.first { $0.date == date(2026, 12, 3) }?.score, 90)
        XCTAssertNil(z.first { $0.date == date(2026, 12, 2) }?.score)
        XCTAssertEqual(z.first?.zeile, 0)   // älteste Woche beginnt am Montag
    }

    func testPixelWeatherAndDistribution() {
        XCTAssertEqual(YearPixels.wetter(score: 90), .klar)
        XCTAssertEqual(YearPixels.wetter(score: 60), .wolkig)
        XCTAssertEqual(YearPixels.wetter(score: 10), .gewitter)
        let z = [YearPixels.Zelle(date: date(2026, 1, 1), spalte: 0, zeile: 0, score: 90),
                 YearPixels.Zelle(date: date(2026, 1, 2), spalte: 0, zeile: 1, score: 95),
                 YearPixels.Zelle(date: date(2026, 1, 3), spalte: 0, zeile: 2, score: nil)]
        XCTAssertEqual(YearPixels.verteilung(z), [.klar: 2])
    }

    func testPixelHitTest() throws {
        let hit = try XCTUnwrap(YearPixels.zelle(at: CGPoint(x: 25, y: 35), size: CGSize(width: 530, height: 70)))
        XCTAssertEqual(hit.spalte, 2); XCTAssertEqual(hit.zeile, 3)
        XCTAssertNil(YearPixels.zelle(at: CGPoint(x: -1, y: 0), size: CGSize(width: 530, height: 70)))
        XCTAssertNil(YearPixels.zelle(at: CGPoint(x: 530, y: 10), size: CGSize(width: 530, height: 70)))
    }

    // MARK: Zeitrad

    func testWheelAngles() {
        let c = CGPoint(x: 100, y: 100)
        XCTAssertEqual(TimeWheel.minute(punkt: CGPoint(x: 100, y: 0), mitte: c), 0)
        XCTAssertEqual(TimeWheel.minute(punkt: CGPoint(x: 200, y: 100), mitte: c), 360)
        XCTAssertEqual(TimeWheel.minute(punkt: CGPoint(x: 100, y: 200), mitte: c), 720)
        XCTAssertEqual(TimeWheel.minute(punkt: CGPoint(x: 0, y: 100), mitte: c), 1080)
        XCTAssertEqual(TimeWheel.minute(punkt: CGPoint(x: 99, y: 0), mitte: c), 0)   // knapp vor Mitternacht rundet auf 00:00
        XCTAssertEqual(TimeWheel.winkel(minute: 360), .pi / 2, accuracy: 0.0001)
    }

    func testWheelTextAndSteps() {
        XCTAssertEqual(TimeWheel.text(minute: 75), "01:15")
        XCTAssertEqual(TimeWheel.verschoben(30, stunden: -1), 1410)
        XCTAssertEqual(TimeWheel.verschoben(1400, stunden: 1), 20)
    }

    // MARK: Nach-dem-Essen-Gang

    func testWalkEvaluation() {
        let t0 = date(2026, 12, 4, 12)
        let s = [PostMealWalk.Schritte(von: t0.addingTimeInterval(-60), anzahl: 50),      // davor, zählt nicht
                 PostMealWalk.Schritte(von: t0.addingTimeInterval(5 * 60), anzahl: 300),
                 PostMealWalk.Schritte(von: t0.addingTimeInterval(30 * 60), anzahl: 400),
                 PostMealWalk.Schritte(von: t0.addingTimeInterval(50 * 60), anzahl: 900)]  // danach, zählt nicht
        XCTAssertEqual(PostMealWalk.auswerten(mealEnd: t0, schritte: s), .erledigt(700))
        XCTAssertEqual(PostMealWalk.auswerten(mealEnd: t0, schritte: Array(s.prefix(2))), .zuWenig(300))
        XCTAssertEqual(PostMealWalk.quote([.erledigt(700), .zuWenig(300)]), 0.5, accuracy: 0.0001)
        XCTAssertEqual(PostMealWalk.quote([]), 0)
    }

    func testWalkTimingAndRequest() throws {
        let t0 = date(2026, 12, 4, 12)
        XCTAssertEqual(PostMealWalk.rest(mealEnd: t0, jetzt: t0), 600)
        XCTAssertEqual(PostMealWalk.rest(mealEnd: t0, jetzt: t0.addingTimeInterval(700)), 0)
        let r = PostMealWalk.anfrage(mealEnd: t0, jetzt: t0, mahlzeit: "Mittag")
        XCTAssertEqual(r.identifier, PostMealWalk.kennung)
        XCTAssertEqual((r.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0, 600, accuracy: 0.001)
        let spaet = PostMealWalk.anfrage(mealEnd: t0, jetzt: t0.addingTimeInterval(5000), mahlzeit: "Mittag")
        XCTAssertEqual((spaet.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0, 1, accuracy: 0.001)
    }

    // MARK: Wochen-Story

    private func week() -> [StoryDay] {
        let schlaf = [7, 8, 6, 7.5, 7, 6.5, 8.5]
        let erholung: [Double] = [50, 80, 60, 70, 65, 90, 47]
        return (0..<7).map { i in
            StoryDay(date: date(2026, 11, 28, 8).addingTimeInterval(Double(i) * 86_400),
                     sleepHours: schlaf[i], steps: 5000 + i * 1000, trained: i % 3 == 0, recovery: erholung[i])
        }
    }

    func testStorySlides() {
        let s = WeekStory.slides(tage: week(), calendar: cal)
        XCTAssertEqual(s.count, 5)
        XCTAssertEqual(s.map(\.id), [0, 1, 2, 3, 4])
        XCTAssertEqual(s[0].gross, "7,2 h")
        XCTAssertEqual(s[2].gross, "3×")                 // i = 0, 3, 6
        XCTAssertEqual(s[3].titel, "Bester Tag")
        XCTAssertEqual(s[3].wetter, .klar)               // Erholung 90
        XCTAssertEqual(s[4].titel, "Die Woche")
        XCTAssertEqual(s[4].wetter, .heiter)             // Schnitt 66
    }

    func testStoryNeedsDataAndNavigates() {
        XCTAssertTrue(WeekStory.slides(tage: Array(week().prefix(2)), calendar: cal).isEmpty)
        XCTAssertEqual(WeekStory.weiter(1, anzahl: 5), 2)
        XCTAssertNil(WeekStory.weiter(4, anzahl: 5))
        XCTAssertEqual(WeekStory.zurueck(0), 0)
        XCTAssertEqual(WeekStory.zurueck(3), 2)
    }

    // MARK: Was hat wirklich geholfen

    /// 24 Tage: die ersten 12 mit „Spaziergang“ (hohe HRV), die übrigen ohne; „Kaffee“ an jedem zweiten Tag, unabhängig davon.
    private func helpDays() -> [HelpDay] {
        let mit: [Double] = [62, 64, 60, 63, 61, 65, 62, 64, 63, 61, 62, 64]
        let ohne: [Double] = [50, 52, 48, 51, 49, 53, 50, 52, 51, 49, 50, 52]
        return (0..<24).map { i in
            var tags: Set<String> = []
            if i < 12 { tags.insert("Spaziergang") }
            if i % 2 == 0 { tags.insert("Kaffee") }
            return HelpDay(date: date(2026, 11, 1).addingTimeInterval(Double(i) * 86_400), tags: tags,
                           outcome: i < 12 ? mit[i] : ohne[i - 12])
        }
    }

    func testHelpFindsRealEffectAndAdmitsUnclear() throws {
        let b = HelpAnalysis.auswerten(tage: helpDays())
        XCTAssertEqual(b.first?.tag, "Spaziergang")
        XCTAssertEqual(b.first?.urteil, .hilft)
        XCTAssertEqual(try XCTUnwrap(b.first).differenz, 12, accuracy: 0.0001)
        XCTAssertEqual(b.first { $0.tag == "Kaffee" }?.urteil, .unklar)
    }

    func testHelpDirectionFlips() {
        let b = HelpAnalysis.auswerten(tage: helpDays(), hoeherIstBesser: false)
        XCTAssertEqual(b.first { $0.tag == "Spaziergang" }?.urteil, .schadet)
    }

    func testHelpNeedsEnoughDays() {
        var d = helpDays()
        for i in 0..<24 { d[i].tags.remove("Spaziergang"); d[i].tags.remove("Kaffee") }
        for i in 0..<9 { d[i].tags.insert("Selten") }   // unter 10 Tage mit Tag
        XCTAssertEqual(HelpAnalysis.auswerten(tage: d).first { $0.tag == "Selten" }?.urteil, .zuWenig)
        XCTAssertEqual(HelpAnalysis.mindestTage, 10)
        XCTAssertEqual(HelpAnalysis.schwelle(anzahlTags: 1), 2.6, accuracy: 0.0001)
        XCTAssertEqual(HelpAnalysis.schwelle(anzahlTags: 3), 3.1, accuracy: 0.0001)
        XCTAssertEqual(HelpAnalysis.schwelle(anzahlTags: 50), 3.5, accuracy: 0.0001)
    }

    func testHelpIdenticalValuesAreUnclearNotHelpful() {
        // Keine Streuung: früher t = ±99 („hilft“), jetzt „unklar“.
        let d = (0..<24).map { i in
            HelpDay(date: date(2026, 11, 1).addingTimeInterval(Double(i) * 86_400), tags: i < 12 ? ["Tee"] : [],
                    outcome: i < 12 ? 60 : 50)
        }
        XCTAssertEqual(HelpAnalysis.auswerten(tage: d).first?.urteil, .unklar)
    }

    func testHelpSmallEffectIsUnclear() {
        // Großer t-Wert durch viele Tage, aber der Unterschied liegt unter 0,5 Standardabweichungen.
        let start = date(2020, 1, 1)
        var d: [HelpDay] = []
        for i in 0..<2000 {
            let even = i % 2 == 0
            let tags: Set<String> = even ? ["Tee"] : []
            let base: Double = 50 + Double(i % 10) * 3
            let outcome: Double = base + (even ? 1 : 0)
            d.append(HelpDay(date: start.addingTimeInterval(Double(i) * 86_400), tags: tags, outcome: outcome))
        }
        XCTAssertEqual(HelpAnalysis.auswerten(tage: d).first?.urteil, .unklar)
    }

    // MARK: Jahr in Pixeln, Stufen

    func testPixelQuantileLevels() {
        let z = (0..<50).map { YearPixels.Zelle(date: date(2026, 1, 1).addingTimeInterval(Double($0) * 86_400), spalte: $0 / 7, zeile: $0 % 7, score: 40 + Double($0) * 0.4) }
        let s = YearPixels.schwellen(z)
        XCTAssertEqual(s.count, 4)
        XCTAssertEqual(s, s.sorted())
        XCTAssertEqual(YearPixels.stufe(40, schwellen: s), 0)
        XCTAssertEqual(YearPixels.stufe(59.6, schwellen: s), 4)
        XCTAssertNil(YearPixels.stufe(nil, schwellen: s))
        XCTAssertTrue(YearPixels.schwellen(Array(z.prefix(3))).isEmpty)
    }

    func testPixelMonths() {
        let z = [YearPixels.Zelle(date: date(2026, 1, 5), spalte: 0, zeile: 0, score: 60),
                 YearPixels.Zelle(date: date(2026, 1, 6), spalte: 0, zeile: 1, score: 80),
                 YearPixels.Zelle(date: date(2026, 2, 2), spalte: 4, zeile: 0, score: nil)]
        let m = YearPixels.monate(z, calendar: cal)
        XCTAssertEqual(m.count, 2)
        XCTAssertEqual(m[0].tageMitWert, 2)
        XCTAssertEqual(m[0].mittel ?? 0, 70, accuracy: 0.0001)
        XCTAssertNil(m[1].mittel)
    }
}
