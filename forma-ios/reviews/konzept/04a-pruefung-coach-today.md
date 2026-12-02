# 04a Statische Prüfung: Coach, Dock, Plus-Entfernung, Today, Sternenhimmel, Glas/Haptik

Bereich A, nur gelesen (git status/diff, Dateien, von Hand gegen die Tests gerechnet). Nichts repariert, nichts committet.
Ergebnis: 1 sicherer Compile-Fehler, 1 sicherer Logikfehler.

## Sichere Fehler (nach Schwere)

### 1. Compile-Fehler: `switch` ohne `return` in mehrteiliger Computed Property
- Datei: `forma-ios/Forma/Features/Coach/CoachView.swift:212-219` (`orbState`)
- Problem: Der Body hat zwei Anweisungen (`if let ... return`, dann `switch`). Der `switch` ist dort eine Anweisung, kein Ausdruck (SE-0380 gilt nur für Bodies mit genau einem Ausdruck). Der Rückgabetyp `CoachCallState` wird nie geliefert: "missing return in getter".
- Fix (1 Zeile): `switch model.phase {` ersetzen durch `return switch model.phase {`.
- Eigentümer: coach

### 2. Logikfehler: Im Anruf wird die Notiz statt der Antwort gesprochen
- Datei: `forma-ios/Forma/Features/Coach/CoachView.swift:457-460` (Zusammenspiel mit `speakLastReply`, Zeile 347, und `CoachChatModel.lastReply`, Zeile 28)
- Problem: `onFinish` hängt bei gesetztem `note` eine zweite Coach-Nachricht an. `lastReply` ist danach die Notiz, und sie ist auch `messages.last`. `speakLastReply()` liest also die Notiz vor, die eigentliche Antwort bleibt stumm. Kein Absturz, nur falsches Verhalten, und nur wenn `note != nil`.
- Fix (1 Zeile): in `onFinish` die Antwort-ID merken und `voice.speak` damit aufrufen. Oder die Notiz vor dem Abschluss an den Antworttext hängen, wie es der `fallback`-Zweig schon macht (Zeile 455).
- Eigentümer: coach

## Geprüft und ok

- Zustandsautomat `CoachCallMachine` und `CoachVoiceSession`: Ereignisse und Effekte stimmen, Barge-in-Rechnung von Hand gegen `CoachCallMachineTests` nachgezogen.
- Orb (`CoachOrb`, `CoachOrbMotion`, `CoachCallState`): Easing und Werte passen zu `CoachOrbTests`.
- Streaming (`CoachChatModel`, `CoachReplySource`, `CoachProviders+Stream`, `CoachStreamDecoder`): passt zu `CoachStreamingTests`. Frühere Funde (fehlendes Foundation, `removeTap`) sind behoben.
- Dock/Tab-Leiste: `AppTab` hat nur noch `today, food, health`. `tabViewBottomAccessory { CoachAskPill }`, `showCoach` und `requestedAction: QuickAction?` sind stimmig. `ScreenTour` nutzt `dock.coach`.
- Plus-Entfernung: Keine toten Verweise auf `PlusAction`, `PlusFlow` oder gelöschte Design-Bausteine. `QuickAction`, `QuickActionFlow`, `NextActionStrip`, `NextOnlyCard` und `NextActions` (`TodayNextOnly`, `TodayFocus`) sind konsistent.
- Today (`TodayView`, `TodayTiles`, `DayRiver`, `SmartTileLogic`, `BreathingSession`): ok, die Tests stimmen mit dem Code überein.
- Design (`FormaSurface`, `FormaStarfield`, `FormaHaptic`, `FormaDisclosure`, `ColorRoles`, `Motion`, `Components`, `DashboardComponents`, `Theme`): keine doppelten Typnamen, keine Aufrufe gelöschter Symbole.
- XcodeGen (`project.yml`) nimmt Verzeichnisse auf, neue Dateien sind automatisch dabei. `Shared/` geht in App und Widget.
- `scripts/check-farben.sh`: "Farbenprüfung ok".

## Nur CI/iPhone kann beweisen

- `CoachDictation.requestAccess` (ca. Zeile 28): Der Callback von `SFSpeechRecognizer.requestAuthorization` läuft nicht auf dem Main-Actor. Ob Swift 6 hier den Hop meckert oder durchlässt, zeigt nur der Compiler.
- `CoachView.changeEntry` (Zeile 301): liest `app` aus der Umgebung in einem `Task` nach `dismiss()`. Ob die Umgebung dann noch gültig ist, zeigt nur das Gerät.
- AVAudioEngine-Tap und AVSpeechSynthesizer beim Barge-in: Echo, Halbduplex und Session-Umschaltung sind nur auf echter Hardware zu prüfen.
- CoreMotion-Neigung (`FormaTiltHub`) und Sternenhimmel-Canvas: Performance und Akku nur auf dem iPhone.
- `glassEffect`, `GlassEffectContainer`, `tabViewBottomAccessory` und `matchedTransitionSource` mit `.zoom`: Verhalten und Optik erst auf iOS 26.
- `@Entry`-Umgebungswerte und `#Predicate` in `@Query`: Makro-Expansion nur mit Xcode prüfbar.
- Swift-6-Sendable bei `AsyncThrowingStream` und `@Sendable`-Closures in `CoachProviders+Stream`: letzte Sicherheit nur vom Compiler.

## Nicht geprüft

- Food, Health, Profil und Einstellungen (Bereich der anderen Eigentümer, siehe `04b-pruefung-food-health-einstellungen.md`).
- `ColorRoles` nur oberflächlich.
- Nichts kompiliert: Ohne Xcode bleibt jedes "ok" eine Lesung, kein Beweis.
