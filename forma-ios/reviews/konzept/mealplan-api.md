# Schnittstelle Wochenplan -> Food (F24 / G3)

Die Schnittstelle gibt es schon im Code; forma-coach liefert nur Gerichte, Food speichert und zeigt sie.

**Gericht:** `MealPlanDish` (`Food/FoodMealPlan.swift`): `name`, `ingredients: [String]`, `kcal`, `protein`, `carbs` je Portion, `portions` (Standard 1).
**Plan speichern:** `MealPlanStore.apply(_ days: [[MealPlanDish]], from: Date, meals: Int, existing: [FoodPlanItem], in: ModelContext)`.
- `days[i]` = Gerichte des Tages `from + i`, in der Reihenfolge der Mahlzeiten aus `MealPlanLogic.slots(meals)` (1 = Hauptmahlzeit, 2 = Mittag/Abend, 3 = Frühstück/Mittag/Abend).
- Ersetzt nur offene Coach-Gerichte (`MealPlanLogic.isCoachDish`) der betroffenen Tage; eigene und schon eingetragene bleiben.
- Einzelnes Gericht tauschen: `MealPlanStore.replace(_ old: FoodPlanItem, with: MealPlanDish, in:)`.
**Anzeige:** Geplantes erscheint in Food als gestrichelte Geisterkarte unter der Mahlzeit; Tippen trägt es ein (`FoodPlanStore.log`). Erfasste und geplante kcal stehen getrennt.
**Einkaufsliste:** entsteht aus den offenen Plan-Einträgen (`FoodPlanLogic.shoppingLines(from:today:)`), Zutaten aus `ingredients`; Sicht „Einkauf“ in Food, Text zum Teilen über `shoppingText`.
**Wunsch an den Coach:** pro Gericht möglichst `ingredients` mit Menge („200 g Quark“), damit die Liste summieren kann; `kcal`/`protein`/`carbs` ehrlich schätzen, `portions` nur bei Mehrfach-Portionen ändern.

## Antworten an forma-coach (Fragen F26 und G3)
**1) F26, Textliste -> Eintrag:** Eine solche Funktion gibt es noch nicht. Heute schätzt nur `FoodVision.estimate(photo:)` (Foto, mit KI-Freigabe) Werte; Einträge tragen kein „Schätzung“-Kennzeichen, die Foto-Ansicht nennt sie im Blatt „Schätzung“. Ohne Freigabe oder Netz bleibt nur Suche/„Kalorien“ (`FoodQuickKcalSheet.entry(kcal:name:meal:date:)`, ohne UI nutzbar, nur Energie bekannt). Bis ich eine Text-Schätzung baue (`FoodVision.estimate(items:)`, gleiche Freigabe, Ergebnis mit `confidence`), öffne nach „Speichern“ die Suche; bei sicherer kcal-Angabe darfst du `FoodQuickKcalSheet.entry` direkt speichern.
**2) G3, Tagesplan lesen:** `FoodPlanDay.summary(day:entries:)` (`Food/FoodPlanDay.swift`) -> `FoodPlanDaySummary` mit `meals` (Mahlzeit, Namen, kcal, Eiweiß), `kcal`, `protein`, `complete`. `entries` = `FoodPlanItem`-Liste des Tages als `item.entry` (nur lesen); Beispiel: `FoodPlanDay.summary(day: d, entries: items.compactMap(\.entry))`.
