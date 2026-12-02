# Food: was gegenüber Yazio, MyFitnessPal, Cronometer und Lose It fehlt

Schon da: Barcode-Scan, Suche, Zuletzt, Favoriten, eigene Lebensmittel und Rezepte, Gramm/Portion, „Wie gestern“-Chips, Wasser, Fasten, Gewicht, Plan, Einkauf, Ziele, Makros.
Ich baue in dieser Reihenfolge (wichtigstes zuerst):
1. **Tage wechseln:** Food zeigt nur heute; nachtragen und gestern ansehen geht nicht. Datumswahl oben, neue Einträge landen am gewählten Tag.
2. **Eintrag bearbeiten:** Heute kann man nur löschen. Tippen auf einen Eintrag ändert Menge und Mahlzeit (Nährwerte rechnen mit).
3. **Schnell-Kalorien:** nur kcal (und Name) eintragen, ohne Produkt, im Blatt „Essen hinzufügen“.
4. **Wochenübersicht:** sieben Balken kcal gegen Ziel, antippbar zum Tag.
5. **Tages-Nährstoffe:** Zucker, Ballaststoffe, Salz, gesättigte Fette als ruhige Zeile (Cronometer-Idee, ohne Tabelle).
Danach, wenn das Limit reicht: ganze Mahlzeit oder Vortag kopieren, Spracheingabe, Kalorienziel je Wochentag.

## Stand (Quelltext, nie kompiliert, nicht committet)
Gebaut: 1 Tage wechseln (Datumswahl, `FoodLogDay`), 2 Eintrag bearbeiten (`FoodEntryEditSheet`, `FoodEntry.rescale`), 3 Schnell-Kalorien (`FoodQuickKcalSheet`, Kachel „Kalorien“), 4 Woche (`FoodWeekStrip`), 5 Tages-Nährstoffe (`FoodDayNutrients`). Tests in `F8FoodTrackingTests`.
Coach-Pille und Erfassen-Feld erscheinen nur beim Runterscrollen (`FoodScrollBars`). Voraussetzung: forma-coach ergänzt `AppState.coachPillVisible` und `tabViewBottomAccessory(isEnabled:)`, sonst bricht der Build.
Offen: Mahlzeit/Vortag kopieren, Spracheingabe, Ziel je Wochentag.

## Welle 2 (Hub-Aufträge)
- F04 Häufig-Raster nach Mahlzeit/Uhrzeit: gebaut. G7 Adaptives Ziel: gebaut (`FoodAdaptive`, Abschnitt in „Ziele“). F09 Alkohol: Tracking gebaut (Kachel „Getränk“, `alcoholGrams`, Zeile „Alkohol“ am Tag); Auswertung Schlaf/HRV später (`FoodAlcohol.grams(of:)`). F24: Schnittstelle in `konzept/mealplan-api.md`, Liste und Plan bestehen schon.
- G12 Foto 2.0: mehrere Speisen und Konfidenz gab es schon; neu nur Tellergrößen-Vergleich im Prompt. Offen: Korrekturen merken, Speisekarten-Modus (F25).
