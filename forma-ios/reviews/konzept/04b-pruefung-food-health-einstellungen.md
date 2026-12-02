# 04b Prüfung Bereich B: Food, Health, Einstellungen, Schlafplan, Training, Farben, Widgets

Stand: statische Prüfung des uncommitteten Diffs, nichts kompiliert, nichts geändert.
Ergebnis: 1 sicherer Fehler, 1 wahrscheinlicher Testfehler (Reihenfolge nach Schwere).

## Sichere Fehler

### 1. Sternenhimmel-Schalter wirkt nicht (Besitzer: farben)

- Datei: `forma-ios/Forma/Features/Profile/SettingsAppearance.swift:46` und `:58`
- Was: Der Schalter "Sternenhimmel" schreibt `BackgroundSettings.starfieldKey = "forma.background.starfield"`. Die Ebene `FormaStarfieldLayer` liest aber `FormaStarfield.enabledKey = "forma.starfield"` (`Forma/Design/FormaStarfield.swift:22`, genutzt in Zeile 92). Der Schalter ändert also nichts. Der Kommentar in `SettingsAppearance.swift:44` behauptet das Gegenteil.
- Folgefehler: `FormaTests/SettingsHierarchyTests.swift:75` prüft nur `BackgroundSettings.starfieldKey`, der Test ist grün und verdeckt den Fehler.
- Fix (1 Zeile): `static let starfieldKey = FormaStarfield.enabledKey` in `BackgroundSettings`.

## Wahrscheinlicher Testfehler

### 2. Fix05-Test rechnet mit altem Verhalten der Erinnerung (Besitzer: schlaf)

- Datei: `forma-ios/FormaTests/Fix05Tests.swift:149` (und :154)
- Was: `CoachNotifier.reconcileBedtime` (`Forma/Features/Coach/CoachNotifier.swift:154-179`) bricht bei fehlenden Messdaten nicht mehr ab, sondern plant mit `hub.sleepNeed(for:)`. Beim ersten Refresh (`.partial`, `DataHub.notify` läuft auch dort) wird jetzt über das echte `UNUserNotificationCenter.current().add` eingereiht. Gelingt das, ruft `replaceBedtimeReminder` (Zeile 241-242) `remove(["forma.bedtime", ...])` auf, und `scheduled` ist leer. Dann schlägt `XCTAssertEqual(scheduled, ["forma.bedtime"])` in Zeile 149 fehl. Nur die letzte Zeile (161) wurde auf beide Ausgänge angepasst.
- Fix (1 Zeile): Zeile 149 und 154 an `replacementAccepted` koppeln, oder `enqueue` im Test einspeisen (Parameter von `reconcileBedtime`), damit das Ergebnis nicht vom echten Notification Center abhängt.

## Geprüft und ohne Befund

- Food: Foto-Speicher, Mahlzeiten-Tag, Ringe, Karten, Erfassen-Feld, Portion, Ziele, Foto-Sheet, `FoodModels` und `F8FoodMealDayTests`. `FoodEntry.photoFile` ist ein optionales Feld mit Standardwert, SwiftData-Leichtmigration reicht, kein VersionedSchema nötig.
- Health: `OrbMotion`, `YearsAccount`, `BreathRateEstimator`, `BreathMeasureView`, `HealthAgeOrb`, `HealthView`, `HealthMonitor`, `BodyAgeView` samt Tests. Testwerte von Hand nachgerechnet.
- Einstellungen: `SettingsIndex`, Seiten, Palette-Popover, `ProfileView`. Suche und Index-Tests nachgerechnet.
- Schlafplan: `SleepPlanner`, `EveningLanding`, `SleepPlanView`, `SleepPlanCard`, `DataHub.sleepNeed(for:)`, Stufen gemessen/geschätzt/manuell. `CoachEngine.swift` ist nicht geändert.
- Training: `TrainingHero`, `TrainingView`, `TrainingHeroTests`.
- Farben und Widgets: `ColorRoles`, `ThemeColors`, `AppTheme`, `Theme`, `Shared/WidgetPalette.swift`, `HealthWidgets/{WidgetStyle,DayWidgets,WeekWidget}.swift` (Targets Forma und HealthWidgets teilen `Shared`, `HealthShortcuts.swift` ist aus dem Widget ausgenommen), `scripts/check-farben.sh`, CI-Workflow, `ColorRolesTests`.
- Neue Dateien liegen unter den XcodeGen-Verzeichnis-Globs (`Forma`, `Shared`, `FormaTests`), keine fehlende Projektdatei.

## Nur CI/iPhone kann beweisen

- Kompiliert alles unter Swift 6 (Strict Concurrency): `@MainActor`-Protokolle `TiltSource`/`ChestSource`, `MainActor.assumeIsolated`, `CMDeviceMotionHandler`-Isolation, `UIImage` über Actor-Grenzen.
- iOS-26-APIs: `glassEffect`, `GlassEffectContainer`, `tabViewBottomAccessory`, `onScrollGeometryChange`, `@Entry`.
- Verhalten von `UNUserNotificationCenter.add` im Test-Host (entscheidet über Fehler 2).
- Foto-Speicher: echte Dateirechte, Aufräumen verwaister Dateien, Speichern aus Kamera/Bibliothek.
- Atemrate: Kalibrierung und Qualität mit echtem Brustsensor (AirPods/Bewegung), Orb-Bewegung bei Reduce Motion.
- Farbkontraste in Hell/Dunkel und auf Widgets (Zahlen im Test stimmen, Wirkung nicht gesehen).
- Migration eines bestehenden Stores mit alten `FoodEntry`-Zeilen auf dem Gerät.
