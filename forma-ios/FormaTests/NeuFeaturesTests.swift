import XCTest
@testable import Forma

/// Tests für Forma/Features/Neu: Körper-Wetter, Herzschlag-Atmen, Energie-Kurve, Tag-Zwilling, Zeitkapsel.
final class NeuFeaturesTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    // MARK: Körper-Wetter

    func testWeatherBands() {
        XCTAssertEqual(BodyWeather.make(recovery: 90, sleep: 90, stress: 10), .klar)
        XCTAssertEqual(BodyWeather.make(recovery: 75, sleep: 75, stress: 25), .heiter)
        XCTAssertEqual(BodyWeather.make(recovery: 60, sleep: 60, stress: 50), .wolkig)
        XCTAssertEqual(BodyWeather.make(recovery: 30, sleep: 30, stress: 20), .neblig)
        XCTAssertEqual(BodyWeather.make(recovery: 40, sleep: 40, stress: 80), .gewitter)
        XCTAssertEqual(BodyWeather.make(recovery: nil, sleep: nil, stress: nil), .wolkig)
    }

    func testEveryWeatherHasNineColors() {
        for w in BodyWeather.allCases { XCTAssertEqual(w.farben.count, 9) }
    }

    func testMeshKeepsEdgesFixed() {
        let p = BodyWeatherMesh.punkte(t: 12.3)
        XCTAssertEqual(p.count, 9)
        XCTAssertEqual(p[0], [0, 0]); XCTAssertEqual(p[2], [1, 0])
        XCTAssertEqual(p[6], [0, 1]); XCTAssertEqual(p[8], [1, 1])
        XCTAssertLessThanOrEqual(abs(p[4].x - 0.5), 0.0601)
        XCTAssertLessThanOrEqual(abs(p[4].y - 0.5), 0.0601)
    }

    // MARK: Herzschlag-Atmen

    func testPulsePeriodIsClamped() {
        XCTAssertEqual(LivePulse.periode(bpm: 60), 1.0, accuracy: 0.0001)
        XCTAssertEqual(LivePulse.periode(bpm: 10), 1.5, accuracy: 0.0001)
        XCTAssertEqual(LivePulse.periode(bpm: 200), 0.5, accuracy: 0.0001)
    }

    // MARK: Energie-Kurve

    private func night(endDay: Int, endHour: Int, hours: Double) -> EnergySleep {
        let end = date(2026, 11, endDay, endHour)
        return EnergySleep(start: end.addingTimeInterval(-hours * 3600), end: end)
    }

    func testChronotypeAndSocialJetlag() throws {
        // Sa 28. und So 29.11. frei: 01:00 bis 09:00. Mo 30.11. und Di 1.12. Arbeit: 00:00 bis 07:00.
        let nights = [
            night(endDay: 28, endHour: 9, hours: 8), night(endDay: 29, endHour: 9, hours: 8),
            night(endDay: 30, endHour: 7, hours: 7),
            EnergySleep(start: date(2026, 11, 30, 23).addingTimeInterval(-0), end: date(2026, 12, 1, 6))
        ]
        let c = try XCTUnwrap(EnergyCurve.chronotyp(nights: nights, calendar: cal))
        // Mitten: frei 300, Arbeit (210 und 150) → Schnitt 180. Jetlag 120.
        XCTAssertEqual(c.socialJetlagMinuten, 120, accuracy: 0.01)
        XCTAssertEqual(c.typ, .mittel)
        XCTAssertLessThan(c.msfscMinuten, 300)   // Korrektur zieht ab, weil frei länger geschlafen wird
    }

    func testChronotypeNeedsEnoughNights() {
        XCTAssertNil(EnergyCurve.chronotyp(nights: [night(endDay: 28, endHour: 9, hours: 8)], calendar: cal))
    }

    func testCurveShape() {
        let k = EnergyCurve.kurve()
        XCTAssertEqual(k.count, 65)
        XCTAssertEqual(k.map(\.wert).min() ?? -1, 0, accuracy: 0.0001)
        XCTAssertEqual(k.map(\.wert).max() ?? -1, 1, accuracy: 0.0001)
        let h = EnergyCurve.hochs(k)
        XCTAssertGreaterThanOrEqual(h.count, 2)
        XCTAssertTrue((2.0...5.0).contains(h[0]), "Vormittagshoch bei \(h[0])")
    }

    func testSleepDebtLowersEnergy() {
        XCTAssertLessThan(EnergyCurve.roh(5, schlafschuldStunden: 4), EnergyCurve.roh(5, schlafschuldStunden: 0))
    }

    func testWindowsAndClock() {
        let f = EnergyCurve.fenster(aufwachenMinuten: 450)
        XCTAssertEqual(f.first { $0.titel == "Training" }?.von, 450 + 540)
        XCTAssertEqual(EnergyCurve.uhrzeit(450), "07:30")
        XCTAssertEqual(EnergyCurve.uhrzeit(1500), "01:00")
    }

    // MARK: Tag-Zwilling

    private func history(_ n: Int = 20) -> [TwinDay] {
        (0..<n).map { i in
            TwinDay(date: date(2026, 10, 1).addingTimeInterval(Double(i) * 86_400),
                    hrv: 50 + Double(i), restingHR: 60 - Double(i) * 0.5,
                    sleepHours: 6 + Double(i % 5) * 0.4)
        }
    }

    func testTwinFindsIdenticalDay() {
        var h = history()
        h[7].nextDayRecovery = 80
        h[7].tags = ["Beine"]
        let t = h[7]
        let heute = TwinDay(date: date(2026, 11, 20), hrv: t.hrv, restingHR: t.restingHR, sleepHours: t.sleepHours)
        let r = DayTwinFinder.finde(heute: heute, historie: h, k: 3)
        XCTAssertEqual(r.count, 3)
        XCTAssertEqual(r[0].tag.date, t.date)
        XCTAssertEqual(r[0].aehnlichkeit, 100)
        XCTAssertEqual(DayTwinFinder.erwarteteErholung(r) ?? -1, 80, accuracy: 0.0001)
        XCTAssertEqual(DayTwinFinder.empfehlung(r), ["Beine"])
    }

    func testTwinNeedsHistoryAndValues() {
        let heute = TwinDay(date: date(2026, 11, 20), hrv: 55, restingHR: 55, sleepHours: 7)
        XCTAssertTrue(DayTwinFinder.finde(heute: heute, historie: history(5)).isEmpty)
        let ohne = TwinDay(date: date(2026, 11, 20), hrv: nil, restingHR: 55, sleepHours: 7)
        XCTAssertTrue(DayTwinFinder.finde(heute: ohne, historie: history()).isEmpty)
    }

    func testTwinIgnoresFuture() {
        let heute = TwinDay(date: date(2026, 10, 3), hrv: 52, restingHR: 59, sleepHours: 6.8)
        // Nur Tage vor dem 3.10. zählen: zu wenig Historie.
        XCTAssertTrue(DayTwinFinder.finde(heute: heute, historie: history()).isEmpty)
    }

    // MARK: Zeitkapsel (7-Tage-Mittel)

    /// Sieben Tage um `mitte` mit gleichen Werten.
    private func capsuleWeek(around mitte: Date, weight: Double?, rhr: Double?, hrv: Double?) -> [CapsuleDay] {
        (-3...3).map { CapsuleDay(date: mitte.addingTimeInterval(Double($0) * 86_400), weightKg: weight, restingHR: rhr, hrv: hrv) }
    }

    func testTimeCapsuleComparesWeekMeans() {
        let heute = CapsuleDay(date: date(2026, 12, 3), weightKg: 80, restingHR: 56, hrv: 60)
        let vorher = (1...6).map { CapsuleDay(date: date(2026, 12, 3).addingTimeInterval(Double(-$0) * 86_400), weightKg: 80, restingHR: 56, hrv: 60) }
        let alt = capsuleWeek(around: date(2026, 11, 3), weight: 82, rhr: 60, hrv: 50)   // 30 Tage davor
        let z = TimeCapsule.zeilen(heute: heute, historie: vorher + alt, calendar: cal)
        let monat = z.filter { $0.vergleich == "vor 1 Monat" }
        XCTAssertEqual(monat.count, 3)
        let rhr = monat.first { $0.name == "Ruhepuls" }!
        XCTAssertEqual(rhr.diff, -4, accuracy: 0.0001)
        XCTAssertEqual(rhr.besser, true)
        XCTAssertEqual(monat.first { $0.name == "HRV" }?.besser, true)     // +20 %
        XCTAssertEqual(monat.first { $0.name == "Gewicht" }?.diff ?? 0, -2, accuracy: 0.0001)
        XCTAssertNil(monat.first { $0.name == "Gewicht" }!.besser)
    }

    func testTimeCapsuleSmallChangeStaysNeutral() {
        let heute = CapsuleDay(date: date(2026, 12, 3), restingHR: 56, hrv: 52)
        let vorher = (1...6).map { CapsuleDay(date: date(2026, 12, 3).addingTimeInterval(Double(-$0) * 86_400), restingHR: 56, hrv: 52) }
        let alt = capsuleWeek(around: date(2026, 11, 3), weight: nil, rhr: 57, hrv: 50)   // −1 bpm, +4 %
        let z = TimeCapsule.zeilen(heute: heute, historie: vorher + alt, calendar: cal)
        XCTAssertNil(z.first { $0.name == "Ruhepuls" }?.besser)
        XCTAssertNil(z.first { $0.name == "HRV" }?.besser)
    }

    func testTimeCapsuleNeedsEnoughDays() {
        let heute = CapsuleDay(date: date(2026, 12, 3), weightKg: 80, restingHR: 56, hrv: 60)
        // Ein einzelner alter Tag und ein einzelner Messtag heute reichen nicht (Mindestens 3 Werte je Fenster).
        let alt = CapsuleDay(date: date(2026, 11, 3), weightKg: 82, restingHR: 60, hrv: 55)
        XCTAssertTrue(TimeCapsule.zeilen(heute: heute, historie: [alt], calendar: cal).isEmpty)
    }
}
