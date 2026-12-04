import XCTest

/// Fährt alle Hauptbildschirme ab und hängt Screenshots an (für die Design-Prüfung in der CI).
final class ScreenTour: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest"]
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapButton(beginningWith prefix: String, timeout: TimeInterval = 4) -> Bool {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
        guard button.waitForExistence(timeout: timeout) else { return false }
        button.tap()
        return true
    }

    /// Tippt den Knopf „… abschließen“ im Dock (nicht die Satzzeilen).
    private func tapCompleteSet() -> Bool {
        let button = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "abschließen")).firstMatch
        guard button.waitForExistence(timeout: 4) else { return false }
        button.tap()
        return true
    }

    private func back() {
        let b = app.navigationBars.buttons.firstMatch
        if b.waitForExistence(timeout: 2) { b.tap() }
        sleep(1)
    }

    /// Die einzige Leiste unten ist `FormaDock` mit festen Kennungen (tab.today, tab.food, tab.training, tab.health).
    /// Es gibt keine System-Tab-Leiste mehr. Das Plus-Menü (`dock.plus`) ist ein Overlay über dem Dock.
    private func tab(_ name: String) {
        let dockTab = app.buttons["tab.\(name.lowercased())"]
        XCTAssertTrue(dockTab.waitForExistence(timeout: 5), "Tab \(name) fehlt im Dock")
        dockTab.tap()
        sleep(1)
    }

    /// Element per Kennung, egal welcher Typ (Text in Buttons wird oft zusammengefasst).
    private func el(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Antippbar, oder zumindest ganz im sichtbaren Bereich (zwischen Kopf und Dock). Kacheln ohne Kasten melden
    /// `isHittable` nicht immer zuverlässig, obwohl sie sichtbar sind; Antippen geht über die Mitte der Fläche.
    private func isShown(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        if element.isHittable { return true }
        let window = app.windows.firstMatch.frame
        let frame = element.frame
        return frame.height > 0 && frame.minY >= window.minY + 60 && frame.maxY <= window.maxY - 110
    }

    private func reveal(_ element: XCUIElement, swipes: Int = 10) -> Bool {
        for _ in 0..<swipes {
            if isShown(element) { return true }
            app.swipeUp()
        }
        return isShown(element)
    }

    private func captureDetail(_ id: String, title: String, screenshot: String) {
        let button = el(id)
        guard reveal(button) else {
            XCTFail("Der Einstieg für \(title) fehlt")
            return
        }
        if button.isHittable { button.tap() } else { button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        guard app.navigationBars[title].waitForExistence(timeout: 3) else {
            XCTFail("Die Detailseite \(title) fehlt")
            return
        }
        shot(screenshot)
        back()
    }

    /// Anpassen öffnen, Karten ↔ Balken des Health Monitors umschalten, Anpassen beenden.
    private func toggleVitalsLayout() -> Bool {
        let edit = el("tiles.edit")
        guard reveal(edit) else { return false }
        edit.tap()
        let toggle = el("tiles.layout")
        // Der Anpassen-Modus ist lang (jede Kachel mit Kopfzeile): erst nach oben, dann zur Sicherheit wieder nach unten.
        for _ in 0..<16 where !isShown(toggle) { app.swipeDown() }
        for _ in 0..<16 where !isShown(toggle) { app.swipeUp() }
        let found = isShown(toggle)
        if found { toggle.tap() }
        finishEditing()
        return found
    }

    /// „Anpassen“ hat keinen sichtbaren Knopf mehr (Hochziehen am Ende). Im UI-Test ist der unsichtbare Ersatz
    /// `tiles.edit` antippbar; `tiles.done` („Fertig“) erscheint nur im Bearbeitungsmodus.
    private func finishEditing() {
        let done = app.buttons["tiles.done"]
        guard reveal(done) else {
            XCTFail("Der Bearbeitungsmodus lässt sich nicht beenden")
            return
        }
        done.tap()
    }

    /// Schließt ein Blatt: erst ein sichtbarer Knopf, sonst nach unten wischen.
    private func dismissSheet() {
        for label in ["Fertig", "Schließen", "Abbrechen"] {
            let b = app.buttons[label].firstMatch
            if b.exists && b.isHittable { b.tap(); sleep(1); return }
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        sleep(1)
    }

    /// Öffnet das Kontextmenü der Coach-Pille (langes Drücken) und tippt den Eintrag mit genau diesem Titel.
    @discardableResult
    private func openQuickAction(_ title: String) -> Bool {
        let dock = app.buttons["dock.coach"].firstMatch
        guard dock.waitForExistence(timeout: 4) else { return false }
        dock.press(forDuration: 1.0)
        let exact = app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
        if exact.waitForExistence(timeout: 3) { exact.tap(); sleep(1); return true }
        return tapButton(beginningWith: title)
    }

    /// F8: der neue Food-Tab. Ein Knopf „Essen hinzufügen“, Wasser tippen, Fasten, Fußzeile (Gewicht, Plan, Einkauf).
    private func tourFoodTab() {
        XCTAssertTrue(el("food.hero").waitForExistence(timeout: 4), "Die Zahl „kcal übrig“ fehlt im Food-Tab.")
        // Bei langen Tagen erscheint das Erfassen-Feld erst beim Hochscrollen (FoodScrollState), bei kurzen steht es sofort.
        let capture = el("food.capture")
        _ = reveal(capture, swipes: 3)
        XCTAssertTrue(capture.waitForExistence(timeout: 4), "Der Knopf „Essen hinzufügen“ fehlt im Food-Tab.")
        shot("31c Food Essen hinzufügen")
        capture.tap()
        sleep(1)
        shot("33b Food Suchen")
        dismissSheet()
        app.swipeDown(); app.swipeDown()
        let addToMeal = el("food.add.dinner")
        if addToMeal.waitForExistence(timeout: 3) {
            addToMeal.tap()
            sleep(1)
            shot("33c Food Zur Mahlzeit")
            dismissSheet()
        } else { XCTFail("Das „+“ an der Hauptmahlzeit fehlt") }
        // Das „…“-Menü der Mahlzeit (Von gestern übernehmen, Vorlagen) ist sichtbar und nicht nur per Langdruck erreichbar.
        let more = el("food.more.dinner")
        if more.waitForExistence(timeout: 3) {
            more.tap()
            sleep(1)
            shot("33d Food Mahlzeit-Menü")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
            sleep(1)
        } else { XCTFail("Das „…“-Menü an der Hauptmahlzeit fehlt") }
        let water = el("food.water")
        if water.waitForExistence(timeout: 3) { water.tap(); shot("31d Food Wasser getippt") } else { XCTFail("Wasser-Leiste fehlt") }
        let fasting = el("food.fasting")
        if fasting.waitForExistence(timeout: 3) {
            fasting.tap()
            shot("31e Food Fasten")
            back()
        } else { XCTFail("Fasten-Leiste fehlt") }
        for (id, name) in [("food.weight", "31f Food Gewicht"), ("food.plan", "31g Food Plan"), ("food.shopping", "31h Food Einkauf")] {
            let item = el(id)
            guard reveal(item) else { XCTFail("\(id) fehlt"); continue }
            item.tap()
            shot(name)
            back()
        }
    }

    /// Prüft die Schnellaktionen am Dock (ersetzen das Plus-Menü), Food und erstellt Bildschirmfotos.
    func testTourPlus() {
        sleep(2)
        XCTAssertFalse(app.buttons["tab.plus"].exists, "Das Plus-Menü ist entfernt.")
        tab("Food")
        XCTAssertTrue(app.navigationBars["Food"].waitForExistence(timeout: 4))
        shot("31 Food")
        app.swipeUp(); shot("31b Food unten"); app.swipeDown(); app.swipeDown()
        tourFoodTab()
        for (title, name) in [("Nährwerte tracken", "33 Nährwerte tracken"), ("Essen planen", "32 Essen planen"),
                              ("Wasser", "34 Wasser"), ("Fasten", "35 Fasten"), ("Gewicht", "36 Gewicht"),
                              ("Stimmung", "36b Stimmung"), ("Koffein", "36c Koffein"), ("Schlafplan", "36d Schlafplan")] {
            guard openQuickAction(title) else { dismissSheet(); continue }
            shot(name)
            if title == "Essen planen" {
                // Der Segment-Knopf im Blatt; ein „Einkauf“-Knopf im Food-Tab dahinter ist verdeckt.
                let shopping = app.segmentedControls.buttons["Einkauf"].firstMatch
                if shopping.waitForExistence(timeout: 2), shopping.isHittable { shopping.tap(); sleep(1); shot("32b Einkaufsliste") }
                // Einkauf starten und Teilen gibt es nur mit offenen Artikeln; ohne Plan fehlen sie, das ist kein Fehler.
                if el("shopping.start").exists { shot("32c Einkauf starten") }
                let share = app.buttons["Einkaufsliste teilen"].firstMatch
                if reveal(share, swipes: 3) { shot("32d Einkauf teilen") }
                let planMode = app.segmentedControls.buttons["Plan"].firstMatch
                if planMode.waitForExistence(timeout: 2), planMode.isHittable { planMode.tap(); sleep(1) }
                let leftovers = el("plan.leftovers")
                if reveal(leftovers, swipes: 4) {
                    leftovers.tap()
                    sleep(1)
                    shot("32e Reste verwerten")
                    let input = el("leftovers.input")
                    if input.waitForExistence(timeout: 2) {
                        input.tap()
                        input.typeText("Reis, Hähnchen, Brokkoli")
                        sleep(1)
                        shot("32f Reste Vorschlag")
                    }
                    dismissSheet()
                } else { XCTFail("„Reste verwerten“ fehlt im Plan-Blatt") }
            }
            dismissSheet(); dismissSheet()
        }
        tab("Today")
        let profile = app.buttons["Profil und Einstellungen"].firstMatch
        if profile.waitForExistence(timeout: 3) {
            profile.tap()
            if tapButton(beginningWith: "Erfolge") { sleep(1); shot("37 Erfolge"); back() }
            if tapButton(beginningWith: "Darstellung") { sleep(1); shot("38 Darstellung") }
        }
    }

    func testTour() {
        XCTAssertTrue(app.buttons["ring.recovery"].waitForExistence(timeout: 6))
        shot("01 Today")

        // Vitalwerte als Balken (F6-02): Umstellen nur im Anpassen-Modus, danach zurück zu Karten.
        if toggleVitalsLayout() {
            let bars = el("health.monitor.metric.respiratoryRate")
            if reveal(bars) { shot("01b Vitalwerte Balken") }
            _ = toggleVitalsLayout()
            for _ in 0..<8 { app.swipeDown() }
        } else {
            XCTFail("Der Umschalter Karten/Balken fehlt im Anpassen-Modus")
        }

        // Today v2: Kopf mit Recovery-Bogen und Strain/Sleep-Kapseln, keine Reiter, kein Datumsschalter.
        for (kind, name) in [("sleep", "06 Sleep"), ("recovery", "04 Recovery"), ("strain", "08 Strain")] {
            let ring = app.buttons["ring.\(kind)"]
            guard ring.waitForExistence(timeout: 3) else { XCTFail("Anzeige \(kind) fehlt"); continue }
            ring.tap()
            if app.descendants(matching: .any)["ring.detail.\(kind)"].firstMatch.waitForExistence(timeout: 4) {
                shot(name)
                if kind == "strain" { break }   // Strain-Detail bleibt offen für den Trend-Teil
                back()
            } else {
                XCTFail("Die Detailseite \(kind) fehlt")
            }
        }

        let ranges = app.segmentedControls.firstMatch
        if reveal(ranges), ranges.buttons.count == 3 {
            XCTAssertFalse(el("trend.window.date").exists)
            ranges.buttons.element(boundBy: 1).tap()
            ranges.buttons.element(boundBy: 2).tap()
            shot("08e Strain Trend")
            let measurements = app.buttons["trend.measurements"]
            if reveal(measurements, swipes: 3) {
                measurements.tap()
                XCTAssertEqual(measurements.value as? String, "Ausgeklappt")
                measurements.tap()
            } else {
                XCTFail("Einzelwerte im Trend fehlen")
            }
        } else {
            XCTFail("Die Trend-Zeiträume fehlen")
        }

        back()
        app.swipeDown(); app.swipeDown()
        XCTAssertFalse(el("today.compact").exists)
        captureDetail("health.monitor.metric.respiratoryRate", title: "Atemfrequenz", screenshot: "08c Health Monitor")
        let stress = el("today.stress.open")
        if reveal(stress) {
            stress.tap()
            if app.navigationBars["Stress Monitor"].waitForExistence(timeout: 3) {
                shot("08d Stress Monitor")
                // Atemübung: nur der Startbildschirm (die laufende Animation hält XCUITest auf).
                let breathe = el("breathing.open")
                if breathe.waitForExistence(timeout: 2) {
                    breathe.tap()
                    if el("breathing.start").waitForExistence(timeout: 3) { shot("08h Atmen") }
                    else { XCTFail("Atemübung öffnet nicht") }
                    let close = el("breathing.close")
                    if close.exists { close.tap() }
                } else { XCTFail("Atmen fehlt im Stress Monitor") }
                back()
            } else { XCTFail("Die Detailseite Stress Monitor fehlt") }
        } else { XCTFail("Der Einstieg für Stress Monitor fehlt") }
        captureDetail("today.energy", title: "Energie", screenshot: "08f Energie")
        // Wochenrückblick als Story (im Rundgang unabhängig vom Wochentag sichtbar).
        let weekly = el("today.weekly.open")
        if reveal(weekly) {
            weekly.tap()
            if el("weekly.story").waitForExistence(timeout: 4) {
                shot("03b Wochenrückblick")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55)).tap()
                shot("03c Wochenrückblick Wert")
                let close = el("weekly.close")
                if close.waitForExistence(timeout: 2) { close.tap() }
                XCTAssertTrue(close.waitForNonExistence(timeout: 3), "Wochenrückblick schließt nicht")
            } else { XCTFail("Wochenrückblick öffnet nicht") }
        } else { XCTFail("Wochenrückblick fehlt") }
        XCTAssertFalse(el("today.activities.title").exists)
        captureDetail("today.steps", title: "Schritte", screenshot: "08b Schritte")
        captureDetail("sleepplan.card", title: "Schlafplan", screenshot: "08i Today Schlafplan")
        if reveal(el("today.hydration")) { shot("08j Today Wasser") } else { XCTFail("Wasserkachel fehlt") }

        // Fitness ist ein eigener Tab im Dock (kein Blatt mehr aus dem Plus-Menü).
        tab("Training")
        shot("09 Training")
        if reveal(el("fitness.muscles")) { shot("09b Training unten") }
        let startButton = app.buttons["training.start"]
        for _ in 0..<8 {
            if startButton.exists && startButton.isHittable { break }
            app.swipeDown()
        }
        if reveal(startButton) {
            startButton.tap()
            sleep(1)
            shot("10 Live-Training")
            if tapCompleteSet() {
                shot("11 Pause")
                let skip = app.buttons["rest.skip"]
                if skip.waitForExistence(timeout: 3) { skip.tap() }
                sleep(1)
                shot("12 Nächster Satz")
                _ = tapCompleteSet()
                if skip.waitForExistence(timeout: 3) { skip.tap() }
            }
            let end = app.buttons["Beenden"]
            if end.waitForExistence(timeout: 3) {
                end.tap()
                if tapButton(beginningWith: "Speichern") {
                    sleep(2)
                    shot("13 Zusammenfassung")
                    _ = tapButton(beginningWith: "Fertig")
                }
            }
        }
        dismissSheet()

        // Plus-Menü: Overlay über dem Dock, nur benutzte Aktionen, „Mehr“ klappt den Rest auf.
        let plus = app.buttons["dock.plus"]
        if plus.waitForExistence(timeout: 3) {
            plus.tap()
            if el("dock.more").waitForExistence(timeout: 3) { shot("14p Plus-Menü") } else { XCTFail("Plus-Menü öffnet nicht") }
            plus.tap()
        } else { XCTFail("Plus im Dock fehlt") }

        tab("Health")
        XCTAssertTrue(app.navigationBars["Health"].exists)
        XCTAssertTrue(app.buttons["health.age"].isHittable)
        shot("14 Health")
        // Runde 3: Tempo, Trend und Quellen liegen auf der Health-Age-Seite.
        app.buttons["health.age"].tap()
        if app.navigationBars["Health Age"].waitForExistence(timeout: 4) {
            shot("14b Health Age")
            if reveal(el("health.age.pace")) { shot("14d Alterungstempo") } else { XCTFail("Das Alterungstempo fehlt") }
            if reveal(el("health.age.trend")) { shot("14e Health Age Trend") } else { XCTFail("Der Health Age Trend fehlt") }
            back()
        } else {
            XCTFail("Die Health-Age-Seite fehlt")
        }
        app.swipeDown(); app.swipeDown()
        captureDetail("health.monitor.metric.respiratoryRate", title: "Atemfrequenz", screenshot: "14f Health Monitor")
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        captureDetail("health.metric.hrv", title: "HRV", screenshot: "15 HRV")
        let edit = app.buttons["tiles.edit"]
        // Der unsichtbare Einstieg gilt für XCUITest oft als „nicht antippbar“, obwohl er im Bild liegt; dann per Koordinate.
        let reached = reveal(edit)
        let onScreen = edit.exists && edit.frame.minY >= 0 && edit.frame.maxY <= app.frame.height
        if reached || onScreen {
            if edit.isHittable { edit.tap() } else { edit.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
            XCTAssertFalse(app.sheets.firstMatch.exists)
            shot("14c Health bearbeiten")
            finishEditing()
        } else {
            XCTFail("Der Bearbeitungsmodus von Health fehlt")
        }

        // Der Coach ist kein Reiter mehr: Die Pille „Frag den Coach“ öffnet den Chat im Vollbild.
        let ask = app.buttons["dock.coach"].firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 4), "Die Pille „Frag den Coach“ fehlt")
        ask.tap()
        sleep(1)
        shot("16 Coach")
        XCTAssertFalse(el("coach.mascot").exists)
        if tapButton(beginningWith: "Wann soll ich") { sleep(2); shot("17 Coach Antwort") }
        // Anruf: nur wenn die Mikrofonfreigabe im Simulator nicht blockiert; sonst fehlt das Bild, der Rundgang läuft weiter.
        let orb = el("coach.orb")
        if orb.exists && orb.isHittable {
            orb.tap()
            if el("coach.call.end").waitForExistence(timeout: 4) {
                shot("18 Coach Anruf")
                el("coach.call.end").tap()
                sleep(1)
            }
        }
        app.buttons["coach.close"].tap()
        sleep(1)

        tab("Today")
        let profile = app.buttons["Profil und Einstellungen"].firstMatch
        if profile.waitForExistence(timeout: 3) {
            profile.tap()
            XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 3))
            shot("19 Profil")
            captureDetail("Body", title: "Body", screenshot: "20 Body")
        } else {
            XCTFail("Das Profil fehlt")
        }
    }
}
