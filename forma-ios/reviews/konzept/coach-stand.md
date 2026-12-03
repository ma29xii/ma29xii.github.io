# Coach-Stand (Session forma-coach), 1. Dezember 2026

Angehalten bei 77 % im 5-Stunden-Fenster. Nichts kompiliert, nichts committet.

## Im Quellcode fertig
- Tab-Leiste: Today, Food, Health; Coach-Pille `dock.coach` als `tabViewBottomAccessory`, Zoom-Übergang, Kontextmenü mit allen Schnellaktionen. Plus-Menü und Plus-Reiter entfernt (`PlusMenu.swift` gelöscht, `QuickAction.swift` und `QuickActionFlow.swift` neu).
- Coach-Chat: `CoachChatModel`, `CoachReplySource`, `CoachStreamDecoder`, `CoachProviders+Stream` (Streaming Anthropic, Rückfall OpenAI), `CoachMarkdown`, `CoachBubbleViews`, `CoachComposer`, `CoachStartPanel`.
- Orb und Anruf: `CoachOrb`, `CoachOrbMotion`, `CoachCallState` (Protokoll `CoachCallEngine`), `CoachCallView`, `CoachVoiceSession`, `CoachDictation` (Pegel), `CoachSpeaker`.
- Schnelleingabe: `QuickEntry` (Wasser, Gewicht, Kaffee) mit `QuickEntryCard`; `NextActionStrip` auf Today (eine Zeile in `TodayView`).
- Tests: `CoachStreamingTests`, `CoachOrbTests`, `QuickEntryTests`, angepasst `PlusCoachTests`, `F6PlusTests`, `ScreenTour`. TESTEN.md T-84 bis T-92.

## Nachtrag (Welle 4 Feinschliff und 5A, im Quellcode)
Impuls pro Wort (`willSpeakRange`), Ring „reagiert“, Recovery-Rand, Voice Processing (`setVoiceProcessingEnabled`), Stille 0,8 s, Unterbrechung und Hintergrund beenden den Anruf mit Hinweis, Untertitel-Schalter, VoiceOver-Wert, `-orbState`. „Beleg“-Chip (`CoachEvidence`) und Mahlzeit-Karte („2 Eier und Toast“ öffnet die Tracker-Suche).

## Nachtrag 2
Barge-in (Mikrofon bleibt beim Sprechen an, Pegel über 0,5 für 8 Bilder stoppt die Stimme), Zustandsautomat `CoachCallMachine` mit Tests, Timer-Karte, Kontext-Chip. Welle 3 geprüft: keine Reste von Plus-Menü oder Coach-Reiter im Code.

## Noch offen
- `CoachAnswerCard`. Apple-API-Namen (Voice Processing, `willSpeakRange`, Unterbrechung) gegen die Online-Doku prüfen. Barge-in-Schwelle am iPhone abstimmen (Echo des Lautsprechers).

## Nicht geprüft
Alles Kompilieren (Swift 6 in Audio-Rückrufen), Pille bei eingeklappter Leiste, Zoom-Übergang, Kontextmenü an der Pille, Orb-Optik, Mikrofon und Sprache auf dem iPhone.

## Nachtrag 3: „Nur das Nächste“ (Logik und Karte fertig, Today-Anbindung offen)
`NextOnlyRules` und `NextOnlyCard` (Plus/NextOnlyCard.swift) mit Tests (`NextOnlyTests`). Verzeihende Serie gibt es schon: `GoalStreak.current(..., forgiving: true)`.

Schnittstelle für forma-farben (TodayView, 5 Zeilen):
1. Schalter `@AppStorage("forma.today.nextOnly")` (Bool), z. B. in „Anpassen“.
2. Ist er an: statt der Kacheln `NextOnlyCard(day: <NextActionRules.Day wie in NextActionStrip>, bedtime: <empfohlene Bettzeit oder nil>, streakDays: GoalStreak.current(endingAt: .now, history: ..., forgiving: true).days) { app.requestedAction = $0 }`.
3. `NextActionStrip` in diesem Modus weglassen.
4. Bettzeit kommt aus DataHub (`sleepPlan`); ohne Wert erscheint kein Band.
5. Ids: `next.action`, `next.bedtime`, `next.reward`.

## Nachtrag 4 (Blöcke aus dem Hub-Auftrag, im Quellcode, nichts kompiliert)
- F05 Kurzbefehle: `HealthShortcuts.swift` mit Intents Essen, Kaffee, Gewicht (öffnen die Blätter) plus Wasser (`AddWaterIntent`); Router-Ziele `logMeal/logCaffeine/logWeight/breathe` in `QuickActionFlow`.
- F26 Essen per Sprache: `QuickEntry.digitsForNumberWords` („Zwei Eier, Toast, Kaffee“ wird Mahlzeit-Karte). Speichern ohne UI hängt an der API von forma-food (Frage gestellt); bis dahin öffnet die Karte die Tracker-Suche.
- F29 Atem-Knopf: `BreathNudge.swift` (Kategorie, Aktion „Atmen“, Delegate, 1 h Pause). Signal liefert forma-schlaf: `await BreathNudge.notify()` bei Spitze aufrufen.
- G3 Wochenplan: `WeekPlan.swift` (Planer, „Basis“/„Genau“, Schlechte-Nacht-Verschiebung), `CalendarBusy.swift` (EventKit nur lesend, Info.plist-Text), `WeekPlanCard.swift`.
  Schnittstelle für Today (forma-farben): `WeekPlanner.plan(.init(weekStart: WeekPlanner.weekStart(for: .now), recovery:, sleepDebtHours: ScoreEngine.sleepDebt(history:)/3600, historyDays:, busyMinutes: nil oder aus CalendarBusy, sessionsPerWeek:))`, dann `WeekPlanner.moveIfBadNight(plan, today: .now, recovery:)`, Karte `WeekPlanCard(plan:onConnectCalendar:)`. Essen: `Day.mealSummary` aus mealplan-api.md, offen.
- Essens-Anschluss G3: Schnittstelle steht in `mealplan-api.md` (`MealPlanDish`, `MealPlanStore.apply`). Offen: Der Coach muss die Gerichte liefern (strukturierte Antwort mit Zutaten samt Menge, Werte als Schätzung gekennzeichnet, nur mit Einwilligung). `Day.mealSummary` bleibt bis dahin leer.
- F29: Signatur `StressSpike.detect(slots:now:lastNotified:)` mit forma-schlaf vereinbart; `BreathNudge.check(slots:)` folgt, sobald deren Datei existiert.
- B3 Konkurrenz-Check (Coach-Bereich): Standard bei Oura/WHOOP/Bevel ist Chat mit den eigenen Daten, Tagesrückblick, Hinweise bei Stress und Wochenplanung. Vorhanden: Chat, Sprache, Morgenbriefing, Beleg-Chip, Stress-Atem (`BreathNudge`), Wochenplan (`WeekPlanText` im Coach, Karte für Today). Fehlt noch: Tagesrückblick am Abend als Coach-Nachricht. Blutdruck, Labore und Live-Activity liegen nicht im Coach-Bereich.

## Nachtrag 5 (Stopp bei 92 %, nichts kompiliert, nichts committet)
- Pille: einzeilig, kompakter (footnote, 36 pt), sichtbares "+" mit 4-6 Aktionen nach Uhrzeit (PillPlusRules) und "Mehr"; Halten bleibt. coachPillVisible unverändert (forma-food).
- Coach-Schlüssel: CoachKeyView (Keychain, Test, Status) + CoachKeyTests. Offen: forma-schlaf verlinkt "Coach" auf der Einstellungsseite.
- Wochenplan: WeekPlanTile(recovery:sleepDebtHours:historyDays:) fertig. Offen: forma-farben hängt sie in Today ein (dazu NextOnlyCard, BreathNudge.check).
- Offen/ungeprüft: Orb-Absturz auf dem iPhone (Verdacht setVoiceProcessingEnabled vor engine.start); @Query in der Pille braucht Model-Environment im Tab-Accessory; CI-Lauf; Tagesrückblick (B3).

## Nachtrag 6 (03.12.)
- DayReview (Abendrückblick), MealEstimateCard (F26, Text -> Schätzung -> Speichern), Tests `MealEstimateTests`.
- #7 Rückblick: `PeriodReview.swift` (Woche/Monat/Jahr "Wrapped", nur Gemessenes), Karte im Coach auf "Wochenrückblick", "Monatsrückblick", "Wrapped". Today-Einbau offen (forma-farben): `PeriodReviewCard(span:)`.
- #12 Coach: `CoachAssist.swift` (Rückfrage bei "trag das ein", Löschen des letzten Eintrags von heute mit Bestätigungskarte, Stufe "Kommentare auf Today" unter Einstellungen -> Coach, `CoachQuiet.level()`). "Ab jetzt …" wird als Angabe gemerkt. Today muss `CoachQuiet.shows(priority:_)` abfragen (offen, forma-farben).
- Nichts kompiliert, nichts committet. Tests: `PeriodReviewTests.swift`.

## Nachtrag 7 (03.12.) Dock
- Mockups: `C:\Users\maxi\Downloads\Forma\IPA\Dock\` (dock-a/b, hell/dunkel). Gewählt: B, ein Dock in einer Zeile (48 pt): Tab-Kapsel (3 Icons, 18 pt), Pille "Frag den Coach", rundes "+" rechts daneben. A (System-Leiste + Pille mit "+" innen) war ca. 130 pt hoch.
- Umgesetzt: `App/FormaDock.swift` (FormaDock, DockPlusButton, DockMetrics), `FormaApp.swift` blendet die System-Leiste aus (`toolbarVisibility(.hidden, for: .tabBar)`) und setzt das Dock per `safeAreaInset`. `CoachAskPill` ist nur noch die Pille. Kennungen `tab.today/food/health`, `dock.coach`, `dock.plus` bleiben; `ScreenTour.tab()` nutzt sie.
- Offen/ungeprüft: Kompilieren, Glas-Optik auf dem Gerät, ob `safeAreaInset` auf dem TabView den Inhalt der Tabs richtig anhebt, Food-Leiste (`FoodHomeView:221`) darüber. Das Minimieren beim Scrollen der System-Leiste entfällt; `coachPillVisible` blendet nur die Pille aus.
- Rückblick-Einstieg: Menü-Chip "Rückblick" (Woche/Monat/Jahr) im Coach-Startbereich (CoachStartPanel). Aus dem Dock-"+" noch nicht: dafür fehlt ein AppState-Feld.
- Rückblick auch aus dem Dock-"+" -> Mehr -> Rückblick: AppState.requestedReview (eine Zeile), CoachView.consumeReview() sendet die Frage lokal.

## Nachtrag 8 (03.12.) Dock zurück auf Variante A
- Maxi lehnt B ab. Zurückgenommen: `FormaDock.swift` gelöscht, System-Leiste + `tabBarMinimizeBehavior(.onScrollDown)` + `tabViewBottomAccessory` wieder da, Pille mit "+" innen (jetzt kompakter: 32 pt hoch, `.caption`), "Mehr" enthält auch "Rückblick". `ScreenTour` wieder auf `app.tabBars`.
- Mockup A' (kleine Kapsel + kleine Pille): `IPA\Dock\dock-aprime-light/dark.png`.
- Grenze: Breite/Icon-Größe der System-Leiste und die Kapsel der Pille sind per öffentlicher API nicht einstellbar. Entscheidung beim Hub.

## Nachtrag 9 (03.12.) Mini-Leiste (Weg 2, Maxis Entscheidung)
- `App/FormaDock.swift` neu: mittige Tab-Kapsel (3 Icons, 44 pt breit), "+" als runder Knopf direkt neben dem Heart-Tab (36 pt = Pillenhöhe), kleine Pille (180 x 36 pt) darüber. System-Leiste per `toolbarVisibility(.hidden, for: .tabBar)` aus, Dock per `safeAreaInset`. Pille blendet beim Scrollen aus (`coachPillVisible`), die Zeile bleibt. "+" -> Mehr -> Rückblick bleibt.
- Kennungen `tab.today/food/health`, `dock.coach`, `dock.plus` bleiben; `ScreenTour.tab()` nutzt sie zuerst; `DockMetricsTests` prüft gleiche Höhe und Breite 180 pt. Mockup: `IPA\Dock\dock-final-hell/dunkel.png`.
- Ungeprüft: Kompilieren, `safeAreaInset` auf TabView, Food-Eingabefeld (`FoodHomeView:221`) stapelt sich über dem Dock, Glas-Optik, System-Minimieren entfällt.
