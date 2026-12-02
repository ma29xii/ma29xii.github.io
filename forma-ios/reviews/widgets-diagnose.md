# Widgets: Diagnose (statisch, ohne Xcode)

Stand: nur gelesen, nichts gebaut. Ob es auf dem iPhone geht, zeigt erst die installierte IPA.

## Was im Projekt stimmt
- Erweiterung `HealthWidgets` (`app-extension`, `com.ma29xii.forma.widgets`) wird in die App eingebettet (`embed: true`), eigene Info.plist mit `com.apple.widgetkit-extension`.
- App und Erweiterung nutzen dieselbe App Group `group.com.ma29xii.forma` (beide Entitlements, eine Konstante `WidgetSnapshotStore.groupID`).
- Geteilter Speicher läuft über Dateien im Gruppenordner (`containerURL(forSecurityApplicationGroupIdentifier:)`), Farben über `UserDefaults(suiteName:)`.
- Die App lädt die Zeitleisten nach jedem Speichern neu (`WidgetBridge`, `WidgetCenter.reloadTimelines`). Zeitleisten-Provider und Platzhalter sind vorhanden.
- Deployment-Target 26.0 bei App und Erweiterung gleich.

## Was am Sideloaden hängen KÖNNTE (wahrscheinlichste Ursache zuerst)
1. **App Group fehlt.** Kostenlose Apple-IDs dürfen keine App Groups registrieren. Sideloadly signiert neu und kann die Gruppe entfernen oder umbenennen. Dann liefert `containerURL(...)` `nil`: App und Widget sehen keinen gemeinsamen Ordner, die App kann nichts übergeben. Die Widgets zeigen jetzt "Daten nicht verfügbar – App öffnen", in der App steht ein Hinweis (`widgetCopyNote`).
2. **Bundle-IDs werden umgeschrieben.** Sideloadly hängt eine Team-Kennung an die IDs an. Die Erweiterungs-ID muss mit der App-ID beginnen, sonst lehnt iOS die Erweiterung ab. Dann fehlen die Widgets in der Galerie ganz.
3. **Erweiterung nicht mit signiert.** Wird die Erweiterung beim Sideloaden entfernt ("Remove extensions") oder nicht neu signiert, erscheint das Widget nie. In Sideloadly die Erweiterungen drinlassen.
4. **Gruppenname passt nicht mehr.** Wurde die Gruppe umbenannt, stimmt die Konstante im Code nicht mehr mit der signierten Gruppe überein. Die App liest dann `nil`, obwohl eine Gruppe existiert.
5. **App-Limit.** Kostenlose Apple-IDs erlauben nur wenige App-IDs. Die Erweiterung zählt als eigene ID.

## Keine Daten trotz funktionierendem Speicher
- Die Widgets bekommen Daten **nur mit verbundenem Google-Konto**. Im Beispielmodus oder ohne Konto schreibt die App absichtlich nichts (`DataHub.publishWidgets`). Dann steht "Health öffnen".
- Wasser und Fasten brauchen die App Group zum Schreiben und Lesen. Auch sie sagen jetzt "Nicht verfügbar".

## Was ich geändert habe
- `WidgetAvailability` (`Shared/WidgetSnapshot.swift`): "Health öffnen" bei vorhandenem Speicher, sonst "Daten nicht verfügbar – App öffnen".
- Today-, Wochen-, Tages-, Wasser- und Fasten-Widget zeigen diesen Zustand statt Strichen oder leer.

## Zum Prüfen auf dem iPhone
1. Widget hinzufügen. Erscheint es nicht: Punkt 2 oder 3.
2. Erscheint es mit "Daten nicht verfügbar – App öffnen": Punkt 1 oder 4, ohne Gruppe geht kein Datenaustausch.
3. Erscheint "Health öffnen": Gruppe geht, App öffnen und Google-Konto verbinden.
