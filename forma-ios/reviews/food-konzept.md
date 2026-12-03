# Food-Konzept F8 (neu)

**Problem heute (F7):** Der Food-Tab ist eine Zeitleiste ohne Struktur: Es gibt keine Ringe, keine Mahlzeiten, und erfasste und geplante kcal verschwinden in einer Liste; der Knopf „Erfassen“ versteckt die Methoden hinter einem Menü, und die Fortschrittsanzeige ist ein dünner Balken mit drei Zahlen. Maxi will Ringe oben, Mahlzeiten mit getrennten erfassten und geplanten kcal und eine klare Hauptaktion „Essen hinzufügen“ – das fehlt, also wirkt F7 wie ein Umlackieren der Vorgänger.
**Neues Konzept:** Oben steht ein großer Kalorienring (Zahl „kcal übrig“, das Geplante als blasser Bogen hinter dem Gegessenen) mit drei kleinen Makro-Ringen darunter; danach folgt der Tag in Mahlzeiten, jede mit eigener Kopfzeile „erfasst · geplant“ und einem „+“ direkt an der Mahlzeit. Die Hauptaktion ist ein fester Knopf „Essen hinzufügen“ unten, der die drei Wege (Scannen, Foto, Suchen) offen zeigt statt in einem Menü zu verstecken; Wasser, Fasten, Plan und Gewicht rücken ruhig nach unten.

## Aufbau (von oben)
1. Ringe: Kalorienring 176 pt (Gegessen = Akzent, Geplant = blasser Bogen), Makro-Ringe Protein / Kohlenhydrate / Fett.
2. „Wie gestern“-Chips (nur wenn es Vorschläge gibt).
3. Mahlzeiten: bei One Meal a Day nur Abend; Frühstück/Mittag/Snack erscheinen, sobald dort etwas steht. Je Mahlzeit: Titel, `erfasst · geplant`, „+“, Zeilen. Geplantes ist blass, Tippen trägt es ein, Wischen nimmt es aus dem Plan.
4. Wasser und Fasten, Fußzeile (Gewicht, Plan, Einkauf).
5. Fester Knopf „Essen hinzufügen“ (Glas) unten.

## Bewusst nicht
Keine Chevrons, keine Erklärtexte, keine neuen Farben; Tokens, Schriften und Bewegung wie im Rest der App.

## Skizze der Screens
```
[ Food            Profil ]
        ◯ 1.240            großer Ring: kcal übrig, blasser Bogen = geplant
     (◯)  (◯)  (◯)         Protein · Kohlenhydrate · Fett
 Wie gestern: [Chip] [Chip]
 Abend                 (+)
 420 kcal erfasst  600 kcal geplant
 ✓ Linsen-Curry         420 kcal
 ◌ Hähnchen mit Reis    600 kcal   (blass, Tippen = gegessen)
 Wasser | Fasten
 Gewicht   Plan   Einkauf
      [ + Essen hinzufügen ]   fester Glas-Knopf
```
Tippen auf „Essen hinzufügen“ oder „+“ öffnet Scannen / Foto / Suchen; das „+“ setzt die Mahlzeit vor.

## Offene Fragen
1. Soll bei One Meal a Day „Abend“ so heißen oder „Mahlzeit“?
2. Makro-Ringe in einer Farbe (jetzt) oder je Makro eine?
3. Wasser/Fasten über oder unter den Mahlzeiten?

## Stand des Codes (nicht committet, nie kompiliert)
- Neu: FoodDayHero, FoodRing, FoodMealDay, FoodMealViews, F8FoodMealDayTests.
- Geändert: FoodHomeView (Mahlzeiten, Knopf „Essen hinzufügen“), FoodHomeParts (alter Hero/Zeitleiste raus), ScreenTour (track.search).
- Gelöscht: FoodTimeline.swift, F7FoodTimelineTests.swift.
- Nichts gestaged, kein CI-Lauf, keine Screenshots.
- Keine weiteren Änderungen am Food bis zum Gesamtkonzept.

## Welle 6B Food 2.0: umgesetzt (nur Quelltext, nie kompiliert, nicht committet)
- Daten: `FoodEntry.photoFile` (optional, leichte Migration), `FoodPhotoStore` (JPEG im App-Container, lokal), Foto aus `FoodPhotoSheet` am ersten Eintrag, Löschen räumt die Datei auf.
- Oben: Ringe, direkt darunter die schmale Kapselzeile Wasser/Fasten; Makro-Ringe in Strain-Blau, Warnbernstein und Sleep-Lavendel (Rollen aus `Theme`/`ColorRoles`). Bei One Meal a Day heißt die Mahlzeit „Hauptmahlzeit“.
- Mahlzeiten: Bildkarte mit Foto (`FoodPhotoCard`), Geisterkarte gestrichelt, sonst Textzeile; „+“ je Mahlzeit.
- Unten das eine Erfassen-Feld „Was hast du gegessen?“ mit Kamera und Barcode (`FoodCaptureField`, Glas).
- Portionsregler 0,5 bis 2 in Vierteln mit Rast-Haptik in `FoodEntryView` (`FoodPortion`).
- Tests: `F8FoodMealDayTests` (Mahlzeiten, Summen, Portion, Foto speichern/löschen, Hauptmahlzeit). `ScreenTour`: Food-Teil auf Erfassen-Feld und „+“ umgestellt.
- Offen: Kompilieren und CI-Screenshots; Geisterkarten des Coach-Plans laufen weiter über `FoodPlanItem`; die Hintergrundfarbe aus dem Foto und der Karten-Übergang (`matchedGeometryEffect`) fehlen noch; `FoodLogView`/`FoodHabitViews` (Altlast) nicht gelöscht.

## B3 Konkurrenz-Check Food (aus Wissen, nicht live recherchiert)
Standard bei MyFitnessPal, Yazio, Cronometer, MacroFactor, Cal AI: Foto-Logging, Barcode, Rezepte, Einkaufsliste, Makros, Wasser/Fasten, Wochenansicht, Tage nachtragen, Mahlzeit von gestern kopieren, adaptives Ziel (MacroFactor), Mikronährstoffe (Cronometer).
Jetzt in Forma: alles bis auf drei. Neu gebaut: „Von gestern übernehmen“ (Langdruck auf die Mahlzeit). Offen: Mikronährstoffe über Zucker/Ballaststoffe/Salz hinaus (Datenquelle fehlt), Export (CSV), Mahlzeiten-Erinnerungen.

## Stand 3.12. (Limit 92 %, gestoppt vor 95 %)
Erledigt: Datum oben weg, Scroll-Automat `FoodScrollState`, sichtbarer Knopf „Wie gestern“ in leeren Mahlzeiten, Wiederholen-Chips „Wie gestern“ entfernt (Raster „Häufig“ bleibt).
Offen (Hub-Lücke 1+3):
- Mikronährstoffe: eigenes `enum FoodMicro` (A, C, D, B12, Folat, Eisen, Calcium, Magnesium, Kalium, Zink, Omega-3; OFF-Keys vitamin-a, vitamin-c, vitamin-d, vitamin-b12, vitamin-b9, iron, calcium, magnesium, potassium, zinc, omega-3-fat, Werte in g/100 g umrechnen) NICHT in `FoodNutrient.allCases` mischen (FoodEntryView/FoodTracking iterieren darüber). Speicher: `FoodProduct.micros100: [String: Double]?` (Default nil, rückwärtskompatibel) und `FoodEntry.microsData: Data?` (+ `rescale`/`init(repeating:)` mitziehen). Tagesziele DGE/EFSA, Detailansicht per Tipp auf `FoodDayNutrients`, Foto/Text-Schätzung nur mit Kennzeichnung „Schätzung“ (Schema in FoodVision erweitern).
- Coach-Schlüssel: FoodVision nutzt schon `CoachProviders.externalCredentials()` (liest Keychain `BundledKeys.anthropicAccount`/`openAIAccount`); keine Änderung nötig, solange forma-coach diese Accounts behält. Nicht mit forma-coach abgestimmt.
