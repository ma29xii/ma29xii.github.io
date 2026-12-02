# 04 Statische Prüfung (ohne Compiler)

Geprüft: alle geänderten und neuen Dateien aus `git status` (Coach, CoachOrb, Anruf-Modus, Tab-Leiste, OrbMotion/AgeOrb, Food F8) samt Tests. Swift 6.0, iOS 26 (`project.yml`). Nichts repariert, nichts committet.
Bei den Tests wurden Erwartungswerte von Hand nachgerechnet (CoachOrbTests, CoachStreamingTests, F8FoodMealDayTests, OrbMotionTests, PlusCoachTests): sie passen zum Code.

## Sichere Fehler (3)

### 1. Build bricht: `FoodRing` doppelt deklariert
- `Forma/Features/Food/FoodRing.swift:4` (neu, `struct FoodRing`) kollidiert mit `Forma/Features/Food/FoodHabitViews.swift:33` (`struct FoodRing<Center: View>`, genutzt in FoodHabitViews:88, :276 und FoodLogView:226). "Invalid redeclaration", auch wenn eine Variante generisch ist.
- Fix: neue Struktur in `FoodDayRing` umbenennen (FoodRing.swift:4, Aufrufe in FoodDayHero.swift:29 und :69).

### 2. Build bricht: `Date` ohne Import
- `Forma/Features/Coach/CoachVoiceSession.swift:1` importiert nur `Observation`, Zeile 10 nutzt `Date?` und Zeile 27 `.now`. `Observation` re-exportiert Foundation nicht.
- Fix: `import Foundation` ergänzen.

### 3. Absturz bei zweitem Start nach Fehler (Laufzeit)
- `Forma/Features/Coach/CoachDictation.swift:105-108`: `removeTap` läuft nur, wenn `engine.isRunning`. Wirft `engine.start()` (Zeile 53) nach `installTap` (Zeile 49), bleibt der Tap hängen. Der nächste `start()` ruft `installTap` erneut auf und stürzt ab ("Tap already installed").
- Fix: in `stop()` `engine.inputNode.removeTap(onBus: 0)` unbedingt aufrufen, nicht nur im `isRunning`-Zweig.

## Nur CI/iPhone kann beweisen
Swift-6-Strenge bei `Task {}` in `CoachChatModel.respond` mit nicht-Sendable `fallback`/`onFinish`; `nonisolated(unsafe) let` als lokale Variable (`CoachDictation.swift:66`) und `SFSpeechRecognizer.requestAuthorization`-Closure aus MainActor-Kontext; Typprüfer-Zeit der langen Modifier-Kette in `CoachView.body` und der `+`-Verkettung `mealRows` (`FoodHomeView.swift:103-108`); `tabViewBottomAccessoryPlacement` als Optional; Zoom-Übergang aus der Pille und Einklappen der Leiste; Mikrofon/Spracherkennung, Vorlesen, Anruf-Ablauf auf dem Gerät; CoreMotion-Neigung am Health-Orb; Orb-Optik und Tempo.
