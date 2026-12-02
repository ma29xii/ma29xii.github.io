# Forma 2.0 · Umsetzungsplan

Stand 1. Dezember 2026 · Architekt · nur Plan, kein Code geändert.
Grundlage: `CLAUDE.md`, `HANDOVER.md`, `02-redesign.md`, `reviews/food-konzept.md`, Code (`git status`, gezielte Greps).
Hinweis: `01-features.md` lag beim Schreiben noch nicht im Ordner. Die Ideen in Abschnitt 2 stützen sich auf Code und Daten, die es heute gibt. Bei Widerspruch zu `01-features.md` gewinnt dieser Plan, weil er gegen den Code geprüft ist.
Kürzel: S = unter 1 Tag, M = 1 bis 3 Tage, L = mehr. Modell: H = haiku, S = sonnet. Denken: l = low, m = medium, h = high.

---

## 0. Zusätze von Maxi (fest eingeplant)

1. **Sternenhimmel als Komponente.** Ein globaler Hintergrund mit kaum sichtbaren, leicht funkelnden Sternen, minimaler Parallax per Geräteneigung, abschaltbar. Eine Komponente im Design-System (`FormaStarfield`), die `ScreenBackground` einhängt. Kein Screen baut eigene Sterne. Welle 3 (Aufgabe 3B).
2. **Coach-Orb und Anruf-Modus** (Vorbild: Lebendigkeit der Grok-App, eigene Forma-Handschrift, nichts kopiert). Eigene Welle 4 mit zwei Rollen: Motion Designer (Orb) und Audio-Ingenieur (Sprache). Siehe Abschnitt 3, Welle 4.

---

## 1. Entscheidungen zu den offenen Fragen (02-redesign.md, Abschnitt 7)

Bereits von Maxi entschieden: One-Meal-Day heißt **"Hauptmahlzeit"**. Makro-Ringe nutzen die **Grundfarben**. Wasser und Fasten stehen als **schmale Zeile unter den Ringen**. Folge: Food 2.0 behält die Ringe aus dem F8-Entwurf (kein reiner Budget-Streifen). Der Streifen aus 02 wird zur eingeklappten Form des Rings beim Scrollen.

| # | Frage | Entscheidung | Begründung (1 Zeile) |
|---|---|---|---|
| 1 | Today = Logo oder dritter Reiter? | **Today bleibt sichtbarer Reiter** (Today, Food, Health), Coach als Kapsel daneben. Das Logo-als-Zuhause entfällt. | Versteckte Gesten sind für ADHS schlecht, und die Regel "kein Extra-Tipp für Standardinhalte" gilt weiter. |
| 2 | Food: Grund erfragen? | **Nicht vorab fragen.** Den F8-Stand weiterbauen, Zwischenstand mit Screenshots zeigen, dann drei Ja/Nein-Fragen (Grau? Zu viele Schritte? Was fehlt?). | Maxi schläft, der F8-Code existiert, Weiterbauen ist umkehrbar. |
| 3 | Sprache: auf dem Gerät oder Echtzeit-Anbieter? | **Auf dem Gerät** (Erkennung und Stimme), Text geht nur mit der bestehenden Zustimmung an den Anbieter. Echtzeit-Anbieter später als Schalter. | `CoachDictation`, `CoachSpeaker` und `CoachVoiceSession` bauen schon so. Kostet nichts, Audio verlässt das iPhone nicht. |
| 4 | Food-Fotos lokal speichern? | **Ja**, im App-Container, nie hochgeladen, außer Maxi sendet bewusst eines an den Coach. | Datenschutz-Standard, kleine SwiftData-Migration (`photoFile` optional). |
| 5 | Recovery-Farben "Eigene": erzwingen oder warnen? | **Warnen** (Chip am Farbpunkt). Nur bei praktisch gleichen Stufen den Wert ablehnen. | Wenig Code, nimmt Maxi nichts weg, die Ampel bleibt trotzdem lesbar. |
| 6 | Eigenes Dock (Plan A) oder nativ (Plan B)? | **Plan B zuerst** (native `TabView`, Coach als Zubehör oder eigener Tab). Plan A nur, wenn Maxi am iPhone sagt, es fühle sich nicht besonders an. | Ohne Xcode lässt sich ein eigenes Dock nicht abstimmen. Plan B ist kostenlos barrierefrei und jederzeit austauschbar. API-Namen vor dem Bau gegen die iOS-26-Doku prüfen. |

---

## 2. Fünf wirklich neue Ideen

Alle nutzen vorhandene Daten (Tageswerte, `HourlyMetrics`, Schlaf, Training, Food, Wasser, Fasten, `HabitExperiment`, `IllnessSignal`, `CoachMemory`). Keine Diagnosen, nur "Zusammenhang in deinen Daten".

| Name | Nutzen | Aufwand |
|---|---|---|
| **Jahre-Konto** (Health Age) | Das Health Age bekommt ein Tageskonto: "Heute minus 0,03 Jahre, wegen Schlaf und Schritten." Jede Gewohnheit erscheint als kleiner Posten, der Orb wandert sichtbar mit. Maxi sieht, dass ein einzelner guter Tag zählt, nicht nur der Trend. | M |
| **Beleg-Antwort** (Coach) | Jede Aussage des Coaches trägt einen "Beleg"-Chip, der die eigenen Rohwerte zeigt (Mini-Verlauf, Vergleich zu deinen letzten 30 Tagen). Der Coach schlägt daraus ein 3-Tage-Experiment vor (`HabitExperiment`), das Maxi mit einem Tipp startet. Kein Wettbewerber zeigt bei jeder Aussage die eigene Datengrundlage. | M |
| **Brustatmung** (Handybewegung) | Handy flach auf die Brust legen: Der Beschleunigungssensor (CoreMotion, Bandpass 0,1 bis 0,5 Hz) misst die echte Atemfrequenz. Die Atemübung führt live (Orb wächst mit dem Einatmen) und zeigt am Ende die Frequenz vor und nach der Übung. Genauigkeit nur auf dem iPhone prüfbar, deshalb als "Übung", nicht als Messwert in die Scores. | M |
| **Abend-Landebahn** (Schlafplan) | Der Schlafplan zählt rückwärts von der Bettzeit: letzte Mahlzeit, Wind-down, Licht aus, je mit eigener Uhrzeit und Erinnerung. Die Zeit der letzten Mahlzeit lernt aus Maxis Food-Log und Schlafqualität (passt zur Hauptmahlzeit). | M |
| **Nur das Nächste** (ADHS-freundlich) | Ein Modus, in dem Today nur eine Karte zeigt: die eine nächste Aktion mit 2-Minuten-Zeitanzeige und sofortiger Belohnung. Serien verzeihen: ein verpasster Tag bricht nichts ab, es gibt automatisch einen Schonfreitag und nie ein rotes "Serie verloren". Zeitblindheit wird mit einem sichtbaren Band "noch 40 Min bis Bettzeit" gestützt (nutzt `NextActionStrip` und `DayRiver`). | S bis M |

Zuordnung: Jahre-Konto in Welle 6 (Health), Beleg-Antwort in Welle 5 (Coach), Brustatmung und Abend-Landebahn in Welle 8, Nur das Nächste in Welle 5 (Today).

---

## 3. Umsetzungswellen

Regeln für alle Wellen: höchstens 2 parallele Sessions. Jede Datei hat genau einen Besitzer pro Welle. Neue Wellen starten erst, wenn die vorige committet ist und die CI grün war. Jede Aufgabe liefert Definition und ersten Aufruf eines neuen Members im selben Commit. Alte Kartentypen (`Plate`, `DashboardCard`, `WidgetCard`) bleiben bis Welle 7 als dünne Weiterleitung bestehen, damit kein Aufrufer in fremden Dateien geändert werden muss.

### Welle 0 · Abschluss der laufenden Sessions (kein neuer Start)

Vor jedem neuen Auftrag muss `git status --short` sauber sein. Aktuell uncommittet (gesehen):

| Besitzer | Dateien | Zu tun |
|---|---|---|
| forma-coach | `CoachView`, `CoachProviders`, `CoachEngine`, alle neuen `Coach*.swift` (Ask-Pill, Bubble, ChatModel, Composer, Dictation, Markdown, Stream, ReplySource, Speaker, StartPanel, StreamDecoder, VoiceSession, VoiceView), `AppState`, `FormaApp`, `PlusMenu`, `Info.plist`, `PlusCoachTests` | Abschluss, committen, CI grün |
| Health-Age-Session | `HealthAgeOrb`, `OrbMotion`, `Runde11HealthTests` | Abschluss, committen |
| Food-F8 (Besitzer klären) | `Food*`, `FoodTimeline` gelöscht, `F8FoodMealDayTests`, `F7FoodTimelineTests` gelöscht | nie kompiliert: CI-Lauf, Fehler beheben, committen |
| beide | `ScreenTour.swift` (von Coach und Food geändert) | eine Session führt zusammen |

Hub-Prüfung zum Abschluss: `git status --short` leer, `git log -5`, neuester CI-Lauf `ipa` und `screens` grün. Erst dann Welle 1. **Das ist die sichtbare Voraussetzung für alles andere.**

### Welle 1 · Zwei sichtbare Fehler weg (Maxi sieht es morgen)

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **1A Farben-Rollen** (4b) | neu `Design/ColorRoles.swift`; `Design/Theme.swift`, `ThemeColors.swift`, `AppTheme.swift` (nur Farblogik), `Design/DashboardComponents.swift` (`DashboardRing.tint`), `Shared/WidgetPalette.swift`, `HealthWidgets/WidgetStyle.swift`, `DayWidgets.swift`, `WeekWidget.swift`, neu `scripts/check-farben.sh`, `.github/workflows/forma-ios.yml` (ein Schritt), `FormaTests/F7ThemeTests.swift`, neu `ColorRolesTests.swift` | Strain in Today, Ringdetails, Wochenrückblick und Widgets zeigt dieselbe wählbare Farbe (Standard #0093E7). Recovery-Ampel wählbar (Klassisch, Farbenblind-freundlich, Einfarbig, Eigene). Widgets lesen `ColorRoles`. CI-Skript schlägt bei Rollen-Hex außerhalb der Erlaubnisliste fehl. | Rollen-Auflösung, Ampel-Unterscheidbarkeit, `tint(.strain)` gleich `Theme.strain`, Skript-Lauf | S / m |
| **1B Schlafplan rechnet immer** (4c) | `Data/SleepPlanner.swift`, `Data/DataHub.swift` (nur `measuredSleepNeed`-Stelle), `Features/SleepPlan/SleepPlanCard.swift`, `SleepPlanView.swift`, `Features/Coach/CoachNotifier.swift`, `FormaTests/Runde12SleepPlanTests.swift`, neu `SleepPlanTierTests.swift` | Plan zeigt immer eine Bettzeit. Stufen gemessen, geschätzt (Basisbedarf, Strain 0) und manuell; bei geschätzt oder manuell kleiner Chip "Basis" bzw. "Manuell". Bettzeit-Erinnerung bleibt bestehen. **`CoachEngine.swift` nicht anfassen**: Rückfall liegt in `SleepPlanner` und wird von `DataHub` aufgerufen. | drei Stufen, Randfälle ohne Daten (alte `nil`-Erwartungen bewusst ändern und im Commit nennen), Erinnerung bleibt | S / m |

Überschneidung: keine (1A Design und Widgets, 1B Daten und Schlafplan).

### Welle 2 · Fundament und Einstellungen

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **2A Fläche, Bewegung, Haptik** | neu `Design/FormaSurface.swift`, neu `Design/FormaHaptic.swift`; `Design/Components.swift`, `Design/DashboardComponents.swift` (Karten), `Design/Motion.swift` | `.formaCard()`, `.formaRaised()`, `.formaGlass()` mit Rückfall bei "Transparenz reduzieren" und "Kontrast erhöhen". Bewegungs-Tokens `press`, `move`, `sheet`, `flow`. Haptik-Tabelle aus 02, Abschnitt 1.7. Alte Karten leiten weiter. | Tokens vorhanden, Rückfälle (Reduce-Transparency-Zweig als reine Logik testbar) | S / **h** (Design, Bewegung) |
| **2B Einstellungen als Hierarchie** (4a, I) | `Features/Profile/ProfileView.swift` (wird zu `SettingsRoot`), neue `Features/Profile/Settings*.swift` (Darstellung, Datenquellen, Mitteilungen, Coach, Food und Ziele, Training und Schlaf, Allgemein, Datenschutz), neu `Design/FormaDisclosure.swift`, `Design/ThemeColors.swift` und `AppTheme.swift` (Picker, jetzt frei) | Startseite acht Zeilen mit Vorschau. Darstellung: Live-Vorschaukopf, drei einklappbare Bereiche (Design, Farben, Hintergrund), "Zurücksetzen". Suche über Zeilen. | Zeilenverzeichnis, Einklappzustand, Suche | S / m |

Überschneidung: keine (2A Komponenten und Tokens, 2B Seiten). 2B verwendet in Welle 2 nur Tokens, die schon existieren; neue Tokens aus 2A werden erst in Welle 3 übernommen.

### Welle 3 · Navigation und Sternenhimmel

Voraussetzung: Welle 0 abgeschlossen. Vor Start liest 3A, was forma-coach in `FormaApp`, `AppState` und `CoachAskPill` schon gebaut hat, und baut darauf auf (keine zweite Tab-Leiste).

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **3A Dock und Plus-Entfernung** (C) | `App/FormaApp.swift`, `App/AppState.swift`, `Features/Plus/*` (Menü löschen, `PlusAction` zu `QuickAction`; Siri-Fälle `scan` und `quickTraining` bleiben), `Features/Today/TodayView.swift` (nur `canOpenMorningBriefing` und Reiter-Verweise), `FormaTests/F6PlusTests.swift`, `PlusCoachTests.swift`, `FormaUITests/ScreenTour.swift` | Reiter Today, Food, Health plus Coach-Eingang, Plus-Menü weg, alle bisherigen Aktionen weiter erreichbar (Food, Today, Kontextmenüs). Kennungen `tab.today`, `tab.food`, `tab.health`, `dock.coach`. Siri und Aktionstaste starten wie vorher. | Aktionen erreichbar, Kennungen, Rundgang | S / m |
| **3B Sternenhimmel** (Maxi-Zusatz 1) | neu `Design/FormaStarfield.swift` (Komponente, Neige-Quelle, Einstellzeile), `Design/Theme.swift` (`ScreenBackground` hängt die Komponente ein), `Features/Health/OrbMotion.swift` (gemeinsame Neige-Quelle herausziehen), `Features/Profile/SettingsAppearance.swift` (eine Zeile "Sterne") | Höchstens rund 60 Sterne, Deckkraft unter 35 %, Grundfarben unverändert, Funkeln per Zeitformel (kein Zustand). Parallax unter 6 pt. Aus bei "Bewegung reduzieren" (statisch), Stromsparmodus, Hintergrund und Bildschirm nicht sichtbar. Eine gemeinsame Neige-Quelle für alle Bildschirme und den Orb (ein `CMMotionManager`, 20 Hz, mit Zähler). Schalter in Darstellung. | Sternpositionen deterministisch, Aus-Zweige, Parallax-Grenze | S / **h** (Animation) |

Überschneidung: keine. `OrbMotion` ist nur nach Abschluss von Welle 0 frei.

### Welle 4 · Coach-Orb und Anruf-Modus (Maxi-Zusatz 2)

Voraussetzung: Wellen 0 und 3. Dateibesitz: `forma-coach` (falls noch aktiv) gibt `CoachVoiceView`, `CoachVoiceSession`, `CoachDictation`, `CoachSpeaker` an Welle 4 ab. 4B darf dieselbe Session sein (kennt die Dateien schon), 4A ist neu.

Gemeinsamer Vertrag (steht in beiden Aufträgen, keine Datei gemeinsam):
- Zustände (Orb): `idle` (ruhig), `listening`, `thinking`, `speaking`, `reacting` (kurzer Ausschlag, z. B. Antwort fertig).
- 4A liest nur `state: CoachVoiceSession.State` und `level: Double` (0 bis 1) und bildet auf seine eigenen Orb-Zustände ab.
- 4B stellt bereit: `CoachCallSession` mit `state`, `level`, `isMuted`, `elapsed`, `start()`, `toggleMute()`, `hangUp()`.

**Orb-Idee (Forma-Handschrift):** Eine Kugel aus mehreren weichen, überlagerten Farbwolken (SwiftUI `Canvas` plus `TimelineView`, zuerst ohne Metal, weil sich ohne Xcode kein Shader abstimmen lässt). Der Rand glüht in der heutigen Recovery-Farbe, der Kern nutzt das Health-Age-Grün und die Akzentfarbe. Der Orb trägt so die Tagesform. Ruhig: Atmung unter 2 %. Hört zu: Oberfläche reagiert auf die Lautstärke. Denkt: langsame innere Drehung. Spricht: pulst mit der Ausgabe (die Systemstimme liefert keine Pegel, daher Impuls pro Wort über `willSpeakRange`; vor Bau gegen die Apple-Doku prüfen). Reagiert: ein einzelner Ring läuft vom Rand. Bei "Bewegung reduzieren" statisch mit Farbwechsel pro Zustand. Pausiert im Hintergrund.

**Anruf-Modus:** Vollbild, Orb in der Mitte, Dauer oben, Untertitel unten (abschaltbar), links "Stumm", rechts "Auflegen" (roter Glasknopf). Kein echtes Telefon, keine CallKit-Einbindung. Gespräch läuft im Takt: Maxi spricht, nach rund 0,8 s Stille geht der Text an den Coach, Antwort streamt und wird gesprochen, Maxi kann dazwischenreden (Echo-Unterdrückung über `setVoiceProcessingEnabled(true)` am Eingang, vor Bau gegen die Doku prüfen). Beim Wechsel in den Hintergrund endet der Anruf mit kurzer Meldung (kein Hintergrund-Audio, schont Akku und Datenschutz).

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **4A Orb und Anruf-Oberfläche** (Apple Senior Motion Designer) | neu `Design/FormaOrb.swift`, neu `Features/Coach/CoachOrbHeader.swift`, `Features/Coach/CoachVoiceView.swift`, `Features/Coach/CoachStartPanel.swift` (Orb oben im Coach) | Orb lebt in fünf Zuständen, ist oben im Coach sichtbar, schrumpft beim Scrollen. Anruf-Vollbild mit Stumm, Auflegen, Dauer, Untertitel. Reduce Motion, VoiceOver ("Anruf, 02:14, stumm"), 44 pt. Vorschau-Zustände für den Rundgang (`-orbState`). | Zustandszuordnung, Pegelbegrenzung, Reduce-Motion-Zweig | S / **h** |
| **4B Anruf-Audio** (iOS-Audio-Ingenieur) | neu `Features/Coach/CoachCallSession.swift`, `CoachVoiceSession.swift`, `CoachDictation.swift`, `CoachSpeaker.swift`, `CoachStreamDecoder.swift` (nur falls nötig), `Resources/Info.plist` (nur bei Bedarf) | `AVAudioEngine`-Pegel, Sprecherwechsel mit Stille-Erkennung, Unterbrechen (Barge-in), Stumm, Auflegen, Audio-Unterbrechungen (Anruf, Siri) sauber, Berechtigungen mit Hinweis wenn verweigert, Zustimmung für externe Dienste gilt auch hier. Swift-6-sicher (keine Nicht-Sendable über `await`). | Zustandsautomat (Stille, Unterbrechen, Stumm) mit simulierten Pegeln, Berechtigung verweigert | S / **h** (einzige Ausnahme: Swift-6-Concurrency in Audio-Rückrufen, sonst teure CI-Schleifen) |

Überschneidung: keine (4A Oberfläche und `Design/`, 4B Audio und Sitzungsmodell). Opus nicht eingeplant. Nur falls Maxi nach dem ersten iPhone-Test sagt, der Orb wirke leblos, einmal Opus/high für 4A.

### Welle 5 · Coach-Karten und Today

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **5A Coach-Aktionen und Beleg-Antwort** (H, Idee 2) | `CoachView`, `CoachProviders`, `CoachEngine`, `CoachChatModel`, `CoachBubbleViews`, neu `CoachActionCard.swift`, `CoachAnswerCard.swift`, `CoachContextChip.swift` | Bestätigbare Aktionskarten (Mahlzeit, Wasser, Gewicht, Timer), Antwortkarten, Kontext-Chip, "Beleg"-Chip mit Rohwerten. Nichts wird ohne Tipp gespeichert. Natürliche Eingabe ("2 Eier und Toast") wird zur Karte. | Parser für Eingaben, Karten ohne Speichern, Beleg zeigt echte Werte | S / m |
| **5B Today und "Nur das Nächste"** (D, Idee 5) | `Features/Today/TodayView.swift`, `TodayTiles.swift`, `SmartTiles.swift`, `Data/SmartTileLogic.swift`, `Design/Tiles.swift`, `InlineTileStack.swift`, neu `Features/Today/NextActions.swift`, `DayRiver.swift` | "Jetzt"-Streifen mit Regeln (testbar), Tagesfluss-Band, Standard sieben Kacheln (neuer Speicherschlüssel mit Migration), Modus "Nur das Nächste", verzeihende Serien. | Regeln je Uhrzeit, Kachel-Migration, Serien-Verzeihen | S / m (**h** nur für `DayRiver`) |

### Welle 6 · Health und Food

| Aufgabe | Dateien (Besitz) | Fertig wenn | Tests | Modell / Denken |
|---|---|---|---|---|
| **6A Health und Jahre-Konto** (F, Idee 1) | `HealthView`, `HealthMonitor` (sechs Kapseln in einer Reihe), `HealthAgeLogic`, `BodyAgeView`, `HealthAgeOrb`, `Data/BodyAge.swift` | Faktoren nach Wirkung, Tageskonto in Jahren, Kapseln mit Normalbereich, Kopf-Kollaps. | Konto-Rechnung, Sortierung | S / m |
| **6B Food 2.0** (E) | `Features/Food/*`, `Data/FoodModels.swift` (`photoFile`), `Data/FoodVision.swift`, Tests Food | F8 weiter: Ringe, Wasser/Fasten-Zeile, Mahlzeitkarten mit Foto, ein Erfassen-Feld, Geisterkarten vom Coach, Portionsregler. Prüfkriterien aus 02 (Bilder, Budget sichtbar, höchstens zwei Tipps). Zwischenstand mit Screenshots an Maxi. | Budget, Portion, Migration, Löschen von Fotos | S / m (**h** für `MealCard`-Übergang) |

### Welle 7 · Training und Aufräumen

| Aufgabe | Dateien | Fertig wenn | Modell / Denken |
|---|---|---|---|
| **7A Training** (G) | `Features/Training/*`, `Features/Today/` nur `TrainingTargetTile` falls vorhanden | Held "Nächstes Training", Muskelkarte als Navigation, Trainings-Dock im Live-Training | S / m |
| **7B Aufräumen und Rundgang** | `Design/Components.swift`, `DashboardComponents.swift` (alte Weiterleitungen löschen), `FoodLogView`, `FoodHabitViews` (nur löschen, wenn ohne Verweis), `ScreenTour.swift` | Kein Duplikat mehr, Rundgang mit neuen Pflichtbildern (Dock, Coach, Anruf, Food, Darstellung, Schlafplan) | H / m |

### Welle 8 · Neue Ideen, Rest

| Aufgabe | Dateien | Fertig wenn | Modell / Denken |
|---|---|---|---|
| **8A Abend-Landebahn** (Idee 4) | `Data/SleepPlanner.swift`, `Features/SleepPlan/*`, `CoachNotifier.swift` | Schritte rückwärts von der Bettzeit mit Erinnerungen, Zeit der letzten Mahlzeit aus Food-Log | S / m |
| **8B Brustatmung** (Idee 3) | `Features/Today/BreathingSession.swift`, neu `Data/BreathRateEstimator.swift`, Tests | Atemfrequenz aus Beschleunigung (reiner Rechenkern testbar mit simulierten Wellen), Übung zeigt vorher und nachher | S / **h** (Signalverarbeitung und Animation) |

---

## 4. Qualitäts-Leitplanken

1. **Sauberer Code, kein Duplikat.** Vor jeder neuen Komponente suchen, ob es sie gibt (`Grep`). Was ersetzt wird, wird im selben Commit gelöscht oder bekommt eine dünne Weiterleitung mit Löschtermin (Welle 7B). Dateien über rund 400 Zeilen werden geteilt, nicht erweitert.
2. **Farben.** Kein fest eingebauter Rollen-Hex außerhalb von `Design/Theme*.swift`, `ThemeColors.swift`, `AppTheme.swift`, `ColorRoles.swift`, `Shared/WidgetPalette.swift` und Tests. `scripts/check-farben.sh` läuft in der CI vor dem Build und bricht bei einem Treffer ab (Aufgabe 1A).
3. **Tests.** Jede Aufgabe liefert Tests für ihre Logik. Reine Optik wird nicht mit weichen Tests abgesichert. Ein geänderter alter Test wird im Commit benannt (nie einen Fehler durch einen weicheren Test verstecken).
4. **Kein lokaler Xcode-Build.** Prüfung nur über GitHub Actions (`ipa`, Unit-Tests, UI-Rundgang). Definition und erster Aufruf eines neuen Members im selben Commit. Apple-APIs (Liquid Glass, `SpeechAnalyzer`, Voice Processing, Tab-Zubehör) vor dem Bau gegen die iOS-26-Doku prüfen, keine erfundenen Namen. Swift 6: keine Nicht-Sendable über `await`, statische Konstanten `nonisolated`.
5. **Dateibesitz.** Nie dieselbe Datei in zwei Sessions. Fremde, uncommittete Änderungen nie anfassen. Nur eigene Dateien mit `git add <pfade>` committen.
6. **Barrierefreiheit.** Dynamic Type bis Accessibility-Größen, VoiceOver-Labels, 44-pt-Ziele, "Bewegung reduzieren" und "Transparenz reduzieren" in jeder neuen Komponente.
7. **Akku.** Dauerhafte Animationen pausieren im Hintergrund, bei "Bewegung reduzieren", im Stromsparmodus und außerhalb des Bildschirms.
8. **Nur am iPhone prüfbar** (Maxi): Google-Import mit echten Werten, Gefühl von Orb, Sternen und Dock-Übergängen, Haptik, Neige-Parallax, Mikrofon und Spracherkennung, Echo bei Anruf, Brustatmung, Glas-Optik bei echter Helligkeit, Siri und Aktionstaste. Berichte trennen: im Quellcode geändert, von CI bestätigt, am iPhone offen.
9. **Modell-Sparsamkeit.** Standard sonnet/medium, haiku für mechanische Aufgaben, high nur bei Design und Animation (Ausnahme dokumentiert in 4B), opus nur mit Begründung (in dieser Planung keine Aufgabe).

---

## 5. Fertige Aufträge (Wellen 1 und 2)

Alle Aufträge enden mit: "Rückgabe: höchstens 10 Zeilen, erste Zeile = Ergebnis, danach geänderte Dateien, Teststand (CI nur lesen, nicht anstoßen), was nur am iPhone prüfbar ist." Grenzen für alle: nicht committen, nicht pushen, fremde Änderungen nie anfassen, keine Schlüssel oder `.env` lesen. Arbeitsordner: `C:\Users\maxi\Downloads\Forma\Forma\forma-ios`.

### Auftrag 1A · Farben-Rollen (sonnet, medium)

```
Du bist iOS-Ingenieur für SwiftUI-Theming und CI-Skripte.
Ziel: Strain und Recovery sind überall in derselben, vom Nutzer wählbaren Farbe. Grundfarben bleiben (Strain #0093E7, Sleep #8E8CFF, Recovery #16EC06/#FFDE00/#FF0026, Schwellen 67/34).
1. Neu Design/ColorRoles.swift: accent, strain, recovery (Ampel mit drei Farben), sleep, aufgelöst aus ThemeStore/ThemeOverrides. Recovery-Sätze: Klassisch (Standard), Farbenblind-freundlich (Blau, Gelb, Orange), Einfarbig, Eigene (warnt über ThemeOverrides.contrast, lehnt nur fast gleiche Stufen ab).
2. DashboardRing.tint(kind:value:) in Design/DashboardComponents.swift liefert nicht mehr fest #66BEF0, sondern ColorRoles. Prüfe RingDetailView, TodayInsightDetails, WeeklyRecap nur lesend, ändere sie nicht.
3. Shared/WidgetPalette.swift um den Recovery-Satz erweitern; HealthWidgets/WidgetStyle.swift, DayWidgets.swift, WeekWidget.swift lesen Rollenfarben statt Hex.
4. Neu scripts/check-farben.sh (bash, grep): schlägt fehl, wenn 0x66BEF0, 0x0093E7, 0x8E8CFF, 0x16EC06, 0xFFDE00, 0xFF0026 außerhalb von Design/Theme*.swift, ThemeColors.swift, AppTheme.swift, ColorRoles.swift, Shared/WidgetPalette.swift und FormaTests/ stehen. In .github/workflows/forma-ios.yml einen Schritt davor einfügen.
Tests: F7ThemeTests anpassen (im Bericht nennen), neu FormaTests/ColorRolesTests.swift (Auflösung, Ampel-Unterscheidbarkeit, tint(.strain) == Theme.strain).
Dateibesitz (nur diese): ColorRoles.swift, Theme.swift, ThemeColors.swift, AppTheme.swift, DashboardComponents.swift, WidgetPalette.swift, die drei Widget-Dateien, check-farben.sh, forma-ios.yml, F7ThemeTests.swift, ColorRolesTests.swift.
Grenzen: nicht committen, nicht pushen, fremde Änderungen nie anfassen (CoachView, CoachProviders, CoachEngine, HealthAgeOrb, OrbMotion, Food*, ScreenTour gehören anderen). Kein Xcode: Definition und erster Aufruf neuer Members im selben Änderungsstand, Swift-6-sicher.
Rückgabe: höchstens 10 Zeilen, erste Zeile = Ergebnis, dann Dateien, Tests, iPhone-Prüfpunkte.
```

### Auftrag 1B · Schlafplan rechnet immer (sonnet, medium)

```
Du bist iOS-Ingenieur für SwiftUI und Zeitberechnung (Schlaf, Erinnerungen).
Problem: "Schlafplan nicht verfügbar", weil DataHub.measuredSleepNeed nil liefert (CoachEngine.measuredSleepNeed verlangt heutige Aktivität und mindestens vier Nächte). Der Plan soll IMMER eine Bettzeit zeigen.
1. In Data/SleepPlanner.swift drei Stufen einführen: gemessen (wie bisher), geschätzt (ScoreEngine.sleepNeed(base:) mit Basisbedarf, fehlende Strain-Daten zählen 0), manuell (gespeicherter Wert, Eingabe in SleepPlanView). Reihenfolge: manuell vor gemessen vor geschätzt.
2. Data/DataHub.swift: neben measuredSleepNeed ein Wert samt Stufe für Plan und Erinnerung; nur diese Stelle ändern. CoachEngine.swift NICHT anfassen (gehört einer laufenden Session), der Rückfall liegt in SleepPlanner.
3. SleepPlanCard.swift und SleepPlanView.swift: bei geschätzt kleiner Chip "Basis", bei manuell "Manuell", bei gemessen keine Kennzeichnung. Keine Erklärtexte, keine Chevrons.
4. Features/Coach/CoachNotifier.swift (ab ca. Zeile 153): Bettzeit-Erinnerung nicht mehr entfernen, wenn nur Messdaten fehlen.
Tests: Runde12SleepPlanTests anpassen (die bisherigen nil-Fälle ändern sich bewusst, im Bericht und Commit nennen), neu FormaTests/SleepPlanTierTests.swift (drei Stufen, kein Verlauf, kein Strain, Erinnerung bleibt).
Dateibesitz (nur diese): SleepPlanner.swift, DataHub.swift, SleepPlanCard.swift, SleepPlanView.swift, CoachNotifier.swift, Runde12SleepPlanTests.swift, SleepPlanTierTests.swift.
Grenzen: nicht committen, nicht pushen, fremde Änderungen nie anfassen (insbesondere CoachView, CoachProviders, CoachEngine). Kein Xcode, Swift 6 strict.
Rückgabe: höchstens 10 Zeilen, erste Zeile = Ergebnis, dann Dateien, Tests, iPhone-Prüfpunkte.
```

### Auftrag 2A · Fläche, Bewegung, Haptik (sonnet, high)

```
Du bist Apple Senior Designer und SwiftUI-Ingenieur für Materialien (Liquid Glass) und Bewegung.
Ziel: ein Fundament, auf dem alle Bildschirme aufbauen. Grundfarben bleiben; es geht um Material, Tiefe, Bewegung, Haptik.
1. Neu Design/FormaSurface.swift: .formaCard() (matt, Radius 24, Innenabstand 20, 0,5-pt-Lichtkante oben, kein Schatten), .formaRaised() (Schatten y 12, Unschärfe 32, Schwarz 35 %), .formaGlass() (glassEffect(.regular), interaktiv mit .interactive(); Gruppen in GlassEffectContainer). Bei "Transparenz reduzieren" wird Glas zu Raised mit 1-pt-Kontur, bei "Kontrast erhöhen" Kontur Weiß 40 %. Glas nie auf Glas. Prüfe die API-Namen gegen die iOS-26-Doku.
2. Design/Motion.swift erweitern: Tokens press (0,97, 120 ms), move (spring 0,4/1,0), sheet (0,3/0,8), flow (smooth 0,45); "Bewegung reduzieren" = Überblenden 150 ms (FormaMotion.calm besteht).
3. Neu Design/FormaHaptic.swift: eine Tabelle (selection, impact medium, success, increase/decrease, alignment, warning), nutzt sensoryFeedback.
4. Components.swift und DashboardComponents.swift: Plate, WidgetCard, DashboardCard auf FormaSurface zurückführen, die alten Namen bleiben als dünne Weiterleitung (kein Aufrufer in fremden Dateien ändern). Doppelten Code löschen.
Tests: Token-Werte, Rückfall-Logik als reine Funktion, bestehende Tests grün (DesignRestTests, Runde11DesignRestTests).
Dateibesitz (nur diese): FormaSurface.swift, FormaHaptic.swift, Motion.swift, Components.swift, DashboardComponents.swift. Theme.swift, ThemeColors.swift, AppTheme.swift gehören nicht dir.
Grenzen: nicht committen, nicht pushen, fremde Änderungen nie anfassen. Kein Xcode; Definition und erster Aufruf im selben Stand; Dynamic Type, VoiceOver, 44 pt.
Rückgabe: höchstens 10 Zeilen, erste Zeile = Ergebnis, dann Dateien, Tests, iPhone-Prüfpunkte (Glas-Optik).
```

### Auftrag 2B · Einstellungen als Hierarchie (sonnet, medium)

```
Du bist Apple Senior Designer und SwiftUI-Ingenieur für Einstellungsseiten.
Ziel: Das Profil (eine lange Form, Datei Features/Profile/ProfileView.swift, 616 Zeilen) wird eine Hierarchie. Der Bereich "Design" (ca. 470 pt hoch, nicht einklappbar) verschwindet von der Startseite.
1. Startseite SettingsRoot: Foto und Name, Suchfeld, acht Zeilen mit Vorschau rechts: Darstellung, Datenquellen, Mitteilungen, Coach, Food & Ziele, Training & Schlaf, Allgemein, Datenschutz & Daten. Inhalt jeder Zeile aus ProfileView verschieben, nichts entfernen, was heute einstellbar ist. Beispieldaten-Schalter bleibt entfernt, gelbe Hinweise nur bei echtem Problem.
2. Unterseite Darstellung: fester Vorschaukopf (Miniatur von Today mit drei Ringen in den gewählten Farben), darunter drei einklappbare Bereiche mit neuer Design/FormaDisclosure.swift (Zustand gemerkt): Design (Raster vier Spalten, gruppiert, zuerst acht, "Alle 28"), Farben (vier Zeilen Akzent, Strain, Recovery, Sleep mit Palette; benutze ColorRoles aus Welle 1 falls vorhanden), Hintergrund (Schein). "Zurücksetzen" am Ende.
3. Suche über ein statisches Zeilenverzeichnis, Sprung zur Zeile.
Regeln: keine Chevrons, keine Erklärtexte, Deutsch (Ring- und Tabnamen Englisch), Dynamic Type, VoiceOver, 44 pt.
Tests: Zeilenverzeichnis vollständig, Suchtreffer, Einklappzustand bleibt.
Dateibesitz (nur diese): ProfileView.swift, neue Features/Profile/Settings*.swift, FormaDisclosure.swift, ThemeColors.swift und AppTheme.swift (nur Picker, nach Abschluss von 1A). Nicht anfassen: Motion.swift, Components.swift, DashboardComponents.swift (gehören 2A).
Grenzen: nicht committen, nicht pushen, fremde Änderungen nie anfassen. Kein Xcode, Swift 6 strict.
Rückgabe: höchstens 10 Zeilen, erste Zeile = Ergebnis, dann Dateien, Tests, iPhone-Prüfpunkte.
```

**Abweichungen 2B** (Stand der Umsetzung)
1. Hintergrund: nur der Schalter "Sternenhimmel" (Standard an, `BackgroundSettings.starfieldKey` = `forma.background.starfield`); keine Intensität. Die Darstellung baut forma-farben.
2. Farben: vier Zeilen mit Popover (`SettingsColors.swift`, 12 Farben, "Eigene", Recovery-Sätze). `ThemeColorPicker` bleibt unverändert, wird aber nicht mehr eingebunden.
3. Coach, Food & Ziele, Training & Schlaf: eigene Seiten, aber nur mit Bestehendem (Morgen-Toggles aus Mitteilungen, `FoodGoalsView`, `SleepPlanView`); keine neuen Einstellungen.
4. `FormaUITests/ScreenTour.swift` Zeile 214 tippt jetzt "Darstellung" statt "Design"; das Bild heißt "38 Darstellung".

---

## 6. Risiken kurz

1. Welle 0 ist der Engpass: Coach, Orb und Food-F8 sind uncommittet und teils nie kompiliert. Ohne grüne CI darf keine neue Welle starten.
2. `ScreenTour.swift` ist von zwei Sessions geändert. Eine Session führt zusammen, bevor Welle 1 den Rundgang braucht.
3. Dock und Orb sind nur auf dem iPhone beurteilbar. Plan B und Canvas-Orb sind bewusst die Varianten, die ohne Xcode abstimmbar bleiben.
4. Apple-API-Namen (Glas, Sprache, Voice Processing, Tab-Zubehör) sind nicht aus dem Gedächtnis zu übernehmen.
