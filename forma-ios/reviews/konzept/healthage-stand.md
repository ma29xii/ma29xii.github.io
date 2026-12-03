# Health-Age-Stand (angehalten bei 77 % im 5h-Fenster)

## Fertig (uncommittet, nicht gebaut)
- `Features/Health/OrbMotion.swift` (neu): `Tilt`, `TiltSource`, `DeviceTiltSource`, `TiltSmoother`, `OrbMotion`.
- `Features/Health/HealthAgeOrb.swift`: Rotation raus, Parallax, Verformung, Lichtreflex, Atmung (9 s). Statisch bei "Bewegung reduzieren".
- `FormaTests/Runde11HealthTests.swift`: `OrbMotionTests` (4 Tests).
- Offen: Swift-6-Build per CI prüfen; Gefühl am iPhone.

## Offen: Aufgabe 6A (Plan 03, Welle 6)
Dateien: `HealthView`, `HealthMonitor` (418 Z.), `HealthAgeLogic`, `BodyAgeView` (759 Z., teilen), `HealthAgeOrb`, `Data/BodyAge.swift`.
Fertig wenn: Faktoren nach Wirkung sortiert, Tageskonto in Jahren (Jahre-Konto), sechs Kapseln in einer Reihe mit Normalbereich als Balkenhintergrund (Farbe nur bei Abweichung), Kopf-Kollaps (Orb schrumpft beim Scrollen in die Navigationsleiste). Tests: Konto-Rechnung, Sortierung.
Spezifikation: `02-redesign.md` Zeilen ca. 195, 278-290, 471, 537.
Nicht dabei: Brustatmung ist Welle 8B (`BreathingSession`, `BreathRateEstimator`), nicht 6A.
Hinweis: 3B will `OrbMotion` später zu gemeinsamer Neige-Quelle (ein `CMMotionManager`) herausziehen.

## Update: 6A umgesetzt (uncommittet, nicht gebaut)
- `YearsAccount.swift` (neu): Jahre-Konto (heute gegen gestern, nach Faktoren), `HealthAgeTrend.account`, `YearsAccountLine`; Aufruf in `HealthView` über `bodyAgeAccount` (BodyAgeView).
- Kopf-Kollaps: `HealthView` (scrollTransition am Orb, Mini-Kugel `HealthAgeMini` in der Leiste ab 170 pt).
- Kapseln: Standard "Balken" (sechs Kapseln) in `HealthMonitor`; Faktoren-Sortierung nach Wirkung bestand schon.
- Test: `FormaTests/YearsAccountTests.swift`.

## Update: Brustatmung (8B) im Quellcode, uncommittet, nicht gebaut
- `Data/BreathRateEstimator.swift` (Rechenkern, `ChestSource`, `DeviceChestSource`), `Features/Today/BreathMeasureView.swift` (neu), `BreathingSession.swift` (Schalter "Atemfrequenz messen", vorher/nachher je 30 s, Zeile in der Zusammenfassung). Test: `BreathRateTests`.
- Nur am iPhone prüfbar: ob die Messung auf der Brust brauchbar ist (Schwellen `minimumAmplitude` 0,0005 g, Filterfenster).
- "Biomarker-Ansicht": im Plan 03 nicht als eigene Aufgabe aufgeführt; Biomarker/Trends bestehen (`BiomarkerComparison`, `MetricDetailView`). Nicht angefasst.

## Update: Orb lebendig + Google-Befund (uncommittet, nicht gebaut)
- `HealthAgeOrb.swift`: Schichten kreisen gegenläufig (0,14/-0,08/0,04 rad/s), Eigendrift (13 s/17 s) ohne Handy, stärkere Atmung (9 s), Töne pulsieren, 60 Einzelpartikel funkeln. Weiter 3200 Partikel, 30 fps, Pfade einmal gebaut. "Bewegung reduzieren"/Hintergrund/nicht sichtbar: statisch. `Format.clock(remaining:)` jetzt nicht mehr privat (CI-Fix).
- Google-Sync: statisch keine sichere Ursache gefunden. Strenge ist Absicht (Fix05Tests: ein defekter Schlafsatz macht den Abruf ungültig). Auffällig: Zeilen mit Quelle "Pixel Watch" oder fremder Plattform werden bei HRV/Ruhepuls/Energie/Training verworfen, nur Schritte und Schlaf haben den Wearables-Fallback. Status/Fehler zeigt das Profil schon (GoogleStatus, syncNote). Nur am iPhone klärbar.

## Stand (Datenschicht, uncommittet, nichts gebaut)
- Erledigt: HealthKit-Typfix (`Set<HKObjectType>`), Quellhinweise aus Today/Health entfernt (`todayDataNotice` gelöscht), Schlaf-Fallback für Nächte ohne Phasen, `DaySnapshotStore.load` mit `.corrupt`-Sicherung, HealthKit-/Snapshot-Fehler in `hub.syncNote`, `DataHub.dashboardDay(on:today:)` (Vortage mit eingefrorenen Scores), Widgets auch ohne Google-Konto (`hasWidgetData`).
- HealthKit-Entitlement nur als `Forma.healthkit.entitlements`, Details in `reviews/healthkit-sideload.md`.
- Offen: CI-Lauf (Swift 6 bei HealthKit), Test zu Widgets ohne Konto prüfen, `history:` der Detailseiten bei Vortagen, Fortschrittsanzeige History-Import, „Keine Messung“-Texte auf Karten, iPhone-Test des Schlafs.
- Nachtrag: Widgets ohne Konto geprüft (kein Hub-Test betroffen, `publishWidgets` läuft in Tests nicht), `history:` der Detailseiten bis zum gewählten Tag gekürzt (kam parallel aus Today), Fortschritt des Historien-Imports (`hub.historyProgress`) in Einstellungen → Diagnose. Swift-6-Durchsicht ohne Fund; CI steht aus.

## Stand 03.12. spät (Runde 3/3b, gestoppt bei 96 % des 5-h-Limits)
- Fertig im Quelltext, nichts gebaut/getestet/committet: Runde 3 (Orb-Leiste weich, Werte-Liste, Info-Popover raus). Runde 3b Teil A: Kurzbefehle-Brücke = `Data/HealthImport.swift` (Parser, Merge, Store), `Data/HealthImportIntent.swift` (Aktion „Health-Daten übernehmen“), `DataHub` (bridge, importHealth, handleOpen, reloadBridge), `FormaApp` (onOpenURL, Notification), `Info.plist` (Schema `forma`), `Profile/HealthBridgeSetup.swift` + Link in `SettingsPages`, `FormaTests/HealthImportTests.swift`.
- Offen: (B) Google-Pfad prüfen (OAuth, Keychain, Sleep-Fallback existieren schon in `GoogleHealthService`; Fehlertexte und „Schlaf kommt in Sleep an“ nicht verifiziert), Anzeigewege Health → Today → Sleep auf leere/falsche Werte prüfen, Share-Eingang (Extension) nicht gebaut, Kurzbefehl-Vorlage als Datei fehlt (nur Anleitung).
- Risiken: Intent/`supportedModes`, `.onOpenURL`-Isolation und `bridge`-Init in `@Observable` nur per CI prüfbar; Kurzbefehl-Format nur am iPhone.
