# 06 Ideen: Widgets, neue Features, Plus-Button

Stand 2. Dezember 2026 · Recherche-Session · nur gelesen und recherchiert, kein Code geändert.
Zweck: Maxi sagt, bisher kamen zu wenige NEUE Features. Diese Datei sammelt Neues, mit Beleg, was Nutzer anderer Apps sich wünschen.

## 0. Vorab: Grenzen dieser Recherche (bitte lesen)

- **`01-features.md` gibt es nicht.** In `reviews/konzept/` liegen nur `02` bis `05` und zwei Stand-Dateien. Ich habe stattdessen den Bestand aus dem Code abgeleitet (`Forma/Features/*`, `Forma/Data/*`, `HealthWidgets/*`, `Shared/*`) und `02-redesign.md`, `05-erstnutzer-review.md` gelesen. Was schon im Code steht, ist unten als "Bestand" markiert und zählt nicht als neu.
- **Reddit ist für mein Suchwerkzeug gesperrt** ("domains not accessible"). r/bevel, r/whoop, r/ouraring konnte ich nicht lesen. Die Bevel-Wünsche kommen stattdessen vom **offiziellen Bevel-Feedback-Board** (Canny, `feedback.bevel.health`), das ist die belastbarere Quelle: echte Stimmenzahlen und Status.
- Die Stimmenzahlen habe ich über ein Lesewerkzeug mit Zusammenfassung geholt. Es zeigt gerundete Zahlen ("4.4k") und nennt eine zweite, unbeschriftete Zahl (vermutlich Kommentare). **Stimmen = die größere Zahl**, das ist eine Annahme. Das Board lässt sich nicht nach Datum sortieren; die Liste ist also die Spitze, nicht alles.
- Nicht lesbar (HTTP 403): WHOOP "2026 what's new". Oura-Details nur aus der Oura-Ankündigung. Yazio, MyFitnessPal, Athlytic, Gentler Streak: nur App-Store- und Herstellertexte (Marketing, nicht Nutzermeinung).
- **Datenlage von Forma:** Echte Messwerte kommen laut `05` nur über Google Health, **kein HealthKit-Import**. Viele Ideen unten hängen daran. Deshalb steht "HealthKit-Import" als eigenes großes Feature.
- "Unsicher" heißt: nicht belegt oder nur aus dem Gedächtnis.

### Bestand (schon im Code, nicht doppeln)

Today mit Ringen, Tagesfluss, "Jetzt"-Streifen, "Nur das Nächste", Morgen-Briefing, Wochenrückblick, Health Monitor, Stress Monitor, Atemübung, Atemfrequenz per Beschleunigungssensor, Health Age mit Jahre-Konto und Was-wäre-wenn, Gewohnheits-Experimente (`HabitExperiment`), Frühwarnung Krankheit v1 (`IllnessSignal`: Hauttemperatur, Ruhepuls, HRV, Atemfrequenz gegen 30-Tage-Bereich), Schlafplan und Abendlandung, Food mit Barcode, Foto-Schätzung (`FoodVision`), Plan, Wasser, Fasten, Training mit Routinen, Supersets, Plattenrechner, Muskelkarte, Rekorde, Live-Training, Erfolge, Share-Karten, Coach mit Chat, Stimme, Anruf, Gedächtnis. Widgets: Today (S/M, Sperrbildschirm), Health Age, Sleep, Steps, Energy, Körpersignale, Fasten, Wasser, Woche (M/L), Controls (Training starten, Wasser, Fasten), Live Activities für Fasten und Training.
Wichtig: Maxis Beispiele **Krankheitsfrühwarnung** und **Foto-Mahlzeiten-Erkennung** gibt es als Version 1 schon. Unten stehen sie als **Ausbau**, nicht als neu.

---

## A) Widgets (15 Vorschläge, nach Wow-Faktor sortiert)

Wow-Faktor = wie sehr jemand das Handy zeigt und sagt "schau mal". Aufwand in Klammern: S/M/L. Die Datenbasis nutzt das bestehende Muster (App-Group-Snapshot, `WidgetBridge`), kein neuer Weg nötig.

| # | Widget | Typ / Größe | Nutzen in einer Zeile | Basis, Aufwand, Beleg |
|---|---|---|---|---|
| 1 | **Coach-Briefing mit Sprachknopf** | Home mittel / groß, interaktiv | Ein Satz vom Coach zum Tag ("Heute locker, HRV 12 % unter deinem Schnitt") und ein Mikro-Knopf startet das Gespräch. | `MorningBriefing`, `CoachCall`, App Intent. M. Eigene Idee, Coach-Zentrum von Forma. |
| 2 | **Muskel-Erholung (Körperkarte)** | Home mittel | Körperfigur mit Muskelgruppen nach Erholung gefärbt: zeigt, was heute dran ist. | `MuscleMap`, Trainingsverlauf. M. Passt zu Bevel-Wunsch Recovery-Zeit (4.4k). |
| 3 | **Wind-down Live Activity** | Live Activity, Dynamic Island, Sperrbildschirm | 30 Min vor Bettzeit: Countdown, Knopf "Atmen 2 Min", dimmt sich weg bei Bettzeit. | `SleepPlanner`, `EveningLanding`, `BreathingSession`. M. Bevel: Sperrbildschirm-Widget 1.5k Stimmen. |
| 4 | **Tagesfluss groß** | Home groß | Das 24-Stunden-Band (Schlaf, Training, Stress, Essen, Jetzt-Strich) als Widget, eine Ansicht für den ganzen Tag. | `DayRiver` als Widget-Ansicht. M. Wirkt anders als jedes Konkurrenz-Widget. |
| 5 | **Training Live Activity 2.0** | Live Activity | Pausen-Timer mit Ton, nächster Satz mit **letztem Gewicht**, Knopf "Satz fertig". | `LiveTrainingActivity`. M. Bevel: Letztes Gewicht 914, Pausenende-Ton 170, Progressive Overload 740. |
| 6 | **Recovery-Zeit "Bereit in 14 h"** | Home klein, Sperrbildschirm rund und Zeile | Zeigt, wann du wieder voll belastbar bist. | Braucht Feature G5. S im Widget. Bevel-Wunsch Nr. 1: 4.4k Stimmen. |
| 7 | **Koffein-Restwert** | Home klein / mittel, Sperrbildschirm | "Noch 84 mg aktiv. Schlafbereit ab 21:40." Der Kaffee wird sichtbar. | Koffein-Log (`QuickAction.caffeine`) plus Halbwertszeit. S. Eigene Idee, Bevel hat Koffein im Journal. |
| 8 | **StandBy-Nachtuhr** | StandBy | Große Uhr, rot getönt für den Nachtmodus, darunter Bettzeit, Weckzeit, Prognose "Morgen eher grün". | Schlafplan-Daten. S. StandBy ist iOS-17-Standard (Valens u. a. unterstützen es). |
| 9 | **Supplement-Checkliste** | Home mittel, interaktiv | Tippen hakt Magnesium, Vitamin D, Kreatin ab; Streak sichtbar. | Braucht G6. M. Bevel: Supplement-Tracking 2.9k Stimmen. |
| 10 | **Essen-Budget mit "Nochmal"-Knöpfen** | Home mittel, interaktiv | Kalorienring plus Makros plus Knöpfe "Frühstück von gestern" (ein Tipp loggen). | `FoodRepeatChips`, App Intent. M. Bevel: weniger Klicks beim Essen 2.5k. |
| 11 | **Strain-Zielband** | Home klein, Sperrbildschirm rund | Strain heute gegen den Zielbereich aus der Recovery ("noch 3,1 bis Ziel"). | Strain-Tagesziel gibt es schon in Fitness. S. Athlytic: "Target Exertion". |
| 12 | **Schritte nach Tageszeit** | Home mittel | Stundenbalken: wann du gelaufen bist, nicht nur wie viel. | `HourlyMetrics`. S. Bevel: Daily Steps 2.2k. |
| 13 | **Stimmung in einem Tipp** | Home klein, interaktiv, Steuerelement | Fünf Stufen, ein Tipp, Serie darunter; auch als Control-Center-Knopf. | `QuickAction.mood`. S. Bevel: Journal und Streak 854. |
| 14 | **Trainingsfenster (Wetter)** | Home mittel | "Bestes Fenster zum Laufen: 17 bis 19 Uhr, 14 Grad, trocken." | WeatherKit. M. Eigene Idee. |
| 15 | **Forma Wrapped als Today-Karte** | Today-Karte (+ Share-Karte) | Woche, Monat, Jahr als Geschichte mit Rekorden, bestem Schlaf, größtem Fortschritt. | `WeeklyRecap`, `ShareCard`. M. Bevel: "Bevel Wrapped" 3.4k Stimmen. |

**Weitere Today-Karten (kein Widget, kleine Ideen):** "Morgen-Vorschau" (erwartete Belastung nach Plan und Kalender), "Experiment läuft" (Tag 4 von 14, was sich bisher ändert), "Krank-Modus" (wenn Frühwarnung greift: Ruhe-Hinweis statt Zielen), "Wochenplan" (Training und Essen der nächsten drei Tage).

### Empfehlung: die 6 besten (Wow mal Machbarkeit mal Bestand)

1. **Coach-Briefing mit Sprachknopf (#1).** Der Coach ist Formas Alleinstellung. Kein Konkurrent legt ihn auf den Home-Screen.
2. **Muskel-Erholung (#2).** Muskelkarte existiert, das Ergebnis ist sofort verständlich und fotogen.
3. **Wind-down Live Activity (#3).** Schlafplan und Abendlandung stehen. Die Live Activity macht sie zum Abendritual.
4. **Training Live Activity 2.0 (#5).** Trifft drei offene Bevel-Wünsche auf einmal (letztes Gewicht, Pausenton, Overload).
5. **Tagesfluss groß (#4).** Neu in der Form, aus vorhandenem Bauteil.
6. **Recovery-Zeit (#6).** Der meistgewünschte Punkt bei Bevel. Als Schätzung ehrlich kennzeichnen ("Basis"). Hängt an G5, kann in einer ersten Fassung einfach aus Strain und HRV rechnen.

Ersatzplatz 7: Koffein-Restwert (#7), billig und überraschend.

---

## B) Neue Features

Legende. **Aufwand:** S (Tage), M (1 bis 2 Wochen), L (mehrere Wochen), XL (Monat plus, braucht Backend, neue Plattform oder neue Datenquelle). **Datenquelle:** GH = Google Health (hat Forma), Lokal = SwiftData auf dem Gerät, Neu = Datenquelle fehlt heute. **BEVEL (n)** = Wunsch steht auf dem Bevel-Feedback-Board, n = Stimmen.

### B1) Wirklich große Features (14, die ersten 10 sind komplett neu)

| # | Feature | Nutzen | Aufwand | Datenquelle | Quelle der Idee |
|---|---|---|---|---|---|
| G1 | **HealthKit-Import (Apple Health als zweite Quelle)** | Wer keinen Google-Health-Zugang hat, sieht heute nur Beispieldaten. HealthKit öffnet die App für jede Apple-Watch. Voraussetzung für G2, G14. | XL | Neu: HealthKit (Schlaf, HRV, Ruhepuls, Training, Gewicht) | `05-erstnutzer-review.md`: keine HealthKit-Anbindung. Athlytic liest nur Apple Health. |
| G2 | **Apple-Watch-App** | Komplikationen, Training starten und loggen am Handgelenk, Haptik-Wecker, Wasser per Tipp. | XL | Neu: WatchConnectivity, HealthKit-Workouts | **BEVEL**: Nutzer wünschen sich eine bessere Watch-App (App-Store-Rezension). Gentler Streak, Athlytic leben von der Watch. |
| G3 | **KI-Wochenplanung** | Der Coach baut Montag eine Woche: Training, Essen, Schlaf, passend zu Recovery und Terminen, und verschiebt sie automatisch, wenn die Nacht schlecht war. | XL | GH, Lokal, Kalender (EventKit) | **BEVEL**: Meal Planning 545 Stimmen, in Arbeit. MyFitnessPal Premium+: "personalisierte Mahlzeitenplanung". |
| G4 | **Adaptive Trainingspläne (Progressive Overload, Deload)** | Die App schlägt Gewicht und Wiederholungen für den nächsten Satz vor, plant Entlastungswochen und passt sich der Recovery an. | L | Lokal (Trainingsverlauf), GH | **BEVEL**: Automated Progressive Overload 740, Strength Trainer mit Gewichten/RIR 334, Letztes Gewicht 914. |
| G5 | **Recovery-Zeit und Muskel-Erholung** | "Bereit in 14 Stunden", pro Muskelgruppe. Beantwortet "Kann ich heute Beine trainieren?". | L | Lokal (Volumen je Muskel), GH (HRV, Schlaf) | **BEVEL (4.4k)**, der meistgewünschte Punkt, geplant (tbd). Kommentar dort: nur sinnvoll "wenn genau und begründet", also Herleitung mitzeigen. |
| G6 | **Supplement- und Medikamenten-Tracking** | Einnahme-Erinnerungen, Abhaken, Barcode, später "Wirkt Magnesium auf meinen Schlaf?". Plus GLP-1-Verlauf (Dosis, Nebenwirkung, Gewicht). | L | Lokal, GH (Wirkung) | **BEVEL (2.9k)**, geplant. Oura "GLP-1 Insights" (Juni 2026), MyFitnessPal GLP-1-Tracking (Winter 2026). |
| G7 | **Adaptive Kalorien- und Makroziele (TDEE)** | Das Ziel passt sich an, wenn Gewicht und Essen zeigen, dass der Bedarf anders ist. | L | Lokal (Essen, Gewicht), GH (Energie) | **BEVEL (2.4k)** "Dynamic Nutrition Goals and TDEE". MacroFactor-Prinzip. MyFitnessPal: Budget passt sich dem Fortschritt an. |
| G8 | **Zyklus- und Hormon-Tracking** | Zyklusphase im Tagesbild, Training und Recovery-Hinweise nach Phase, Hauttemperatur als Eisprungsignal. | XL | GH (Hauttemperatur), Lokal (Eingabe). Ob die Google-API Zyklusdaten liefert: **unsicher**, nicht geprüft. | **BEVEL**: Wunsch, Zyklusdaten nur lesend mit dem Partner zu teilen. Oura hat Zyklus-Insights (aus Gedächtnis, nicht belegt). Sensibel: Daten nur lokal, Datenschutz klar. |
| G9 | **Blutdruck und Labor-Import** | Blutdruck eintragen oder lesen, Laborbefund (PDF) hochladen, Werte neben Schlaf und Puls sehen, Coach erklärt. | XL | Neu: manuell, PDF (Texterkennung), Health. Blutdruck in der Google-API: **unsicher**. | Oura Lab Uploads (30. Juni 2026), WHOOP Advanced Labs (65 Marker, Quest) und Blood Pressure Insights, **BEVEL** "Blood Pressure to Biology" ist ausgeliefert (Release Notes). Hinweis: Wellness, keine Diagnose. |
| G10 | **Freunde und Gruppen** | Freunde per Link, Wochen-Rangliste für Schlaf oder Strain, jede Kennzahl einzeln freigeben, Gruppen-Challenge. | XL | Neu: Backend (CloudKit oder eigener), Lokal | **BEVEL (923, "planned soon")** "Community". Wünsche: Freundschaftsanfrage per Link/QR, Freigabe je Kennzahl, Leagues wie WHOOP. Datenschutz: standardmäßig privat. |
| G11 | **Krankheitsfrühwarnung 2.0 und Krank-Modus** *(Ausbau von `IllnessSignal`)* | Hinweis kommt als Mitteilung, nicht erst beim Öffnen. Krank-Modus senkt Strain-Ziele, blendet Streaks aus, schlägt Ruhe vor. | M bis L | GH (Hauttemperatur, Ruhepuls, HRV, Atmung) | **BEVEL (899)** "Sickness algorithm detection": Nutzer sagen, Oura warnt vorher, Bevel erst wenn man schon krank ist. Oura Health Radar / Symptom Radar. |
| G12 | **Foto-Mahlzeit 2.0** *(Ausbau von `FoodVision`)* | Mehrere Speisen pro Foto, Portionsgröße per Tellerabgleich, Korrekturen merkt sich die App, Speisekarte als Foto. | M bis L | Kamera, Lokal, LLM (`FoodVision`) | MyFitnessPal Meal Scan (Premium, Winter 2026) und Cal AI als Marktmaßstab. Oura "Meals" laut Wareable. |
| G13 | **Auto-Workout-Erkennung** | Training wird erkannt und vorgeschlagen, auch Yoga und Pilates mit wenig Bewegung. | L | GH (Puls, Bewegung), später Watch | **BEVEL**: neuer Wunsch "Auto Workout Detection like Motra". Oura: bessere Erkennung für über 40 Aktivitäten (2026). |
| G14 | **Lauf- und Rad-Modul** | GPS-Lauf mit Pace, Zonen, Intervallen, Rennprognose. | XL | Neu: Standort, GH, Watch | **BEVEL**: Strukturierte Intervalle (101, erledigt) und Garmin-Strength (354). Forma ist heute Kraft-lastig. |

**Meine Reihenfolge der 8 größten Hebel** (Nutzen für Maxi und Machbarkeit mit Forma-Bestand):
1. **G5 Recovery-Zeit und Muskel-Erholung** (größter Bevel-Wunsch, Bauteile da).
2. **G4 Adaptive Trainingspläne** (drei Bevel-Wünsche in einem, Maxi trainiert mit Hevy).
3. **G11 Krankheitsfrühwarnung 2.0** (Basis steht, wenig Aufwand, hoher Nutzen).
4. **G3 KI-Wochenplanung** (Coach-Alleinstellung).
5. **G6 Supplement-Tracking** (zweitgrößter Wunsch, Daten lokal, klar abgrenzbar).
6. **G7 Adaptive Kalorienziele** (Food hat schon Gewicht und Essen).
7. **G1 HealthKit-Import** (öffnet die App für alle, aber XL; sollte vor G2 und G13 kommen).
8. **G12 Foto-Mahlzeit 2.0** (Bestand vorhanden, Nutzer erwarten es 2026).

Später: G8 Zyklus, G9 Blutdruck/Labor, G10 Freunde, G14 Lauf. Alle XL, mit Datenschutz- und Backend-Fragen.

### B2) Weitere neue Features (S bis M)

| # | Feature | Nutzen | Aufwand | Datenquelle | Quelle der Idee |
|---|---|---|---|---|---|
| F01 | **Sync ohne App zu öffnen** | Widgets und Zahlen sind aktuell, ohne die App zu starten. | M | GH, Hintergrundaufgaben | **BEVEL (3.2k)**, "planned soon". Forma hat Hintergrundabruf, aber iOS bestimmt die Zeit (README). |
| F02 | **Nickerchen im Schlafbedarf und Score** | Ein Mittagsschlaf zählt vom Schlafziel der Nacht ab. | S bis M | GH (Schlafphasen) | **BEVEL (2.7k)**. |
| F03 | **Schritte nach Tageszeit** | Sehen, wann man gelaufen ist, und Bewegungspausen erkennen. | S | GH (`HourlyMetrics`) | **BEVEL (2.2k)** "Daily Steps". |
| F04 | **Essen: Häufig-Raster und Vorschläge nach Uhrzeit** | Zwei Tipps für Stammessen, Frühstück steht morgens oben. | S bis M | Lokal | **BEVEL (2.5k)** "Reduce Clicks For Adding Food". Wünsche: Favoriten, Raster, Zeit-Vorschläge. Bestand: `FoodRepeatChips` (Ausbau). |
| F05 | **Kurzbefehle und Siri für Essen, Wasser, Kaffee** | "Hey Siri, Kaffee geloggt." Aktionstaste, Automationen. | S | App Intents (`QuickAction` besteht) | **BEVEL**: Kommentare im 2.5k-Beitrag (Shortcuts für Favoriten, Wasser, Kaffee). |
| F06 | **Letztes Gewicht je Übung einblenden** | Beim Satz steht "letztes Mal 62,5 kg x 8". | S | Lokal (`ExerciseProgress`; Stand im Code **vor dem Bau prüfen**) | **BEVEL (914)**, "planned soon". |
| F07 | **Ton und Haptik am Pausenende** | Handy liegt, du hörst, wann es weitergeht. | S | Lokal | **BEVEL (170)**, in Arbeit. |
| F08 | **Journal mit Tags, Serie und Wirkung** | Tägliche Tags (Alkohol, spät gegessen, Sauna, Stress). Nach 30 Tagen: "An Alkoholtagen ist deine HRV 14 % niedriger." | M | Lokal, GH | **BEVEL (854)** "Journal als Gewohnheits- und Streak-Tracker". Ursprung WHOOP Journal (aus Gedächtnis). |
| F09 | **Alkohol-Tracking mit Schlaf- und HRV-Effekt** | Macht den Zusammenhang sichtbar, ohne zu belehren. | S bis M | Lokal, GH | Eigene Idee; **BEVEL** hat Tabak-Menge (erledigt) und Auto-Koffein (erledigt). |
| F10 | **Wetter-Trainingsfenster** | Bester Zeitpunkt für Lauf oder Spaziergang. | S bis M | WeatherKit | Eigene Idee. |
| F11 | **Kalender-Abgleich** | Termine vor 8 Uhr verschieben die Bettzeit nach vorn, Trainingszeit nur in freien Fenstern. | M | EventKit | Eigene Idee, Baustein für G3. |
| F12 | **Jetlag- und Zeitzonen-Assistent** | Schlafplan wandert Tag für Tag auf die neue Zeit. | M | Lokal, Standort | Eigene Idee. Wochen-Widget hatte schon einen Zeitzonen-Fehler (HANDOVER). |
| F13 | **Wasserziel nach Wetter und Training** | Ziel steigt an heißen Tagen und nach Schweiß. | S | WeatherKit, GH (Training) | Eigene Idee. Bestand: Smart-Wasser-Erinnerung. |
| F14 | **Koffein-Kurve und Cut-off-Zeit** | Zeigt, wann der letzte Kaffee noch schlafverträglich ist. | S bis M | Lokal | Eigene Idee, Bestand: Koffein-Schnellaktion. |
| F15 | **Ruhetag und aktive Erholung vorschlagen** | "Heute Spaziergang statt Beine." | S bis M | GH | Gentler Streak: Tagesvorschläge inkl. Ruhe und aktive Erholung (App-Store-Text). |
| F16 | **Aktivitätspfad und Fitness-Prognose** | Zeigt, wohin sich Fitness in den nächsten Tagen bewegt. | M | GH, Lokal | Gentler Streak "Activity Path" mit Vorhersage (App-Store-Text). |
| F17 | **Überlastungs-Warnung (Belastungsverhältnis akut zu chronisch)** | Warnt, wenn die Woche deutlich über dem Schnitt liegt. | M | GH, Lokal | Athlytic Training Load (App-Store-Text; Warnfunktion selbst nicht belegt). |
| F18 | **Resilienz und aufgestauter Stress** | Mehrwochen-Wert: Wie gut steckst du Stress weg? | M | GH (HRV, Ruhepuls) | Oura "Daily Resilience" (laut Oura-Datenzugriff). |
| F19 | **Tages-Check-in zu fester Uhrzeit** | Jeden Abend um 20:30 eine Mitteilung mit dem Wichtigsten. | S | Lokal (`MorningBriefing`) | **BEVEL (878, erledigt)** "Daily Report": Nutzer wollten genau das. Bestätigt, dass es gewünscht ist. |
| F20 | **Monats- und Arztbericht als PDF** | Ein Blatt für Arzt oder Trainer. | M | Lokal, GH | **BEVEL** "Monthly Recap" (Board). WHOOP: Clinician-Zugang. |
| F21 | **CSV-Export und -Import** | Daten gehören dir. Import aus anderen Apps. | M | Lokal | **BEVEL** "CSV upload" (14, in Prüfung). |
| F22 | **Daten nach Zeitraum löschen** | Einen Zeitraum entfernen, ohne alles zu verlieren. | S | Lokal | Oura "Data Deletion" (Juni 2026). |
| F23 | **Hevy-Import** | Workouts aus Hevy übernehmen. | M | Hevy-API | **BEVEL (1.0k)** "Hevy App integration", in Prüfung. Maxi nutzt Hevy selbst (MCP-Werkzeuge in seiner Umgebung). |
| F24 | **Rezepte und Einkaufsliste aus dem Wochenplan** | Plan wird zur Liste. | M | Lokal | MyFitnessPal Winter 2026: Rezeptsammlung, Instacart-Partnerschaft. |
| F25 | **Speisekarten-Modus** | Foto der Karte, die App schlägt passende Gerichte zum Rest-Budget vor. | M | Kamera, LLM | Eigene Idee, Folge von G12. |
| F26 | **Essen per Sprache über den Coach** | "Zwei Eier, Toast, Kaffee" und es ist geloggt. | S bis M | `CoachDictation`, `QuickEntry` | MyFitnessPal Voice Log (Premium). |
| F27 | **Meditation und Atemprogramme** | Reihen mit 5/10/20 Minuten, Verlauf. | M | Lokal | **BEVEL**: Wunsch "Meditation" (Board, wenige Stimmen). Bestand: Atemübung. |
| F28 | **Cardio-Blöcke im Krafttraining** | Hyrox und CrossFit: Rudern, Ski-Erg, Sprints im Plan. | M | Lokal | **BEVEL**: "Cardio exercises in strength builder" (3 Stimmen). Klein, aber Nischen-Zielgruppe. |
| F29 | **Stress-Spitze erkennen und Atem vorschlagen** | Mitteilung bei längerer Stressphase mit Atem-Knopf. | S bis M | GH (HRV, Puls) | Eigene Idee, Bestand: Stress Monitor. |
| F30 | **Smart-Wecker (Weckfenster)** | Weckt im leichten Schlaf, sonst zur Weckzeit. | M | GH, AlarmKit (iOS 26, **vor Bau prüfen**) | WHOOP und Oura haben Weckfunktionen (aus Gedächtnis, nicht belegt). |
| F31 | **Wochen-Mission (Solo-Challenge)** | Eine Mini-Aufgabe pro Woche ("5 x vor 23 Uhr im Bett"). Ein Schritt in Richtung G10. | S bis M | Lokal | Apple Fitness Wettbewerbe (Prinzip), eigene Idee. |
| F32 | **Körperzusammensetzung und Waage** | Fett-, Muskeltrend aus Smart-Waagen. | S | GH (Gewicht), später HealthKit | **BEVEL (99)** "Smart Scale Integration". |
| F33 | **Claude-/MCP-Anschluss für die eigenen Daten** | "Frag Claude zu meinen Daten" über Kurzbefehl oder Server. | M bis L | Lokal, Export | **BEVEL (1.5k, in Arbeit)** "Claude connector / MCP". Forma-Besonderheit: Daten bleiben lokal. |
| F34 | **iPad- und Mac-Layout** | Größere Ansicht für Planung und Rückblick. | M bis L | Alle | **BEVEL (1.5k)** Web/Computer-App, Android 960. Ein iPad-/Mac-Layout ist der billigste Weg. |
| F35 | **Spotlight und App-Intents für Fragen** | "Wie war meine Nacht?" in Siri und Spotlight. | S bis M | App Intents | Apple Intelligence (Workout Buddy, watchOS 26): Trend zu Assistenz am System. |

Zusammen **49 Punkte** (14 große, 35 kleinere). Etwa die Hälfte trägt einen Bevel-Beleg (Spalte "Quelle der Idee", Kennzeichen **BEVEL** mit Stimmenzahl). Nicht neu, sondern Ausbau von Bestand: G11, G12, F04, F14, F29.

### B3) Was die Konkurrenz gerade tut (Einordnung)

- **Oura (Ring 5, Mai/Juni 2026):** Health Radar (Blutdruck-Signale, Atmung nachts), GLP-1-Verlauf, Live-Aktivität mit Sperrbildschirm-Widgets, Lab-Uploads, Datenlöschung. Quelle: techcrunch.com und ouraring.com (unten).
- **WHOOP (2025/26):** Blood Pressure Insights, Advanced Labs (Quest), Healthspan, verbesserte iOS-Sperrbildschirm-Widgets, Live Activity. Community-Wünsche: Stress im Widget, bessere Live-Activity-Ansicht (Forum, Juni und Oktober 2026).
- **Apple (watchOS 26):** Sleep Score, Hypertonie-Hinweise, Workout Buddy. Der KI-Gesundheitscoach (Mulberry / "Health+") wurde laut Bloomberg im Februar 2026 verkleinert. **Das ist Formas Chance:** Der Platz für einen persönlichen Coach ist bei Apple vorerst frei.
- **MyFitnessPal (Winter 2026):** KI-Foto-Logging, GLP-1, Rezepte, Instacart. Cal AI wurde gekauft.
- **Bevel:** Hat Google Health (Fitbit Air) angebunden, Blutdruck, "Bevel Intelligence" mit Tagesrückblick (3.0). Zeigt: Der Markt rückt auf Forma zu. Bevel-Nutzer sind die engste Zielgruppe.

---

## C) Plus-Button: behalten oder nicht?

### Entscheidung: Behalten, aber als einzelnes sichtbares "+" statt als Tab oder Raster

Kurz: Der **Plus-Tab** und das **Raster mit 11 Kacheln** bleiben weg (die Begründung in `02-redesign.md` stimmt: Doppelung, kostet einen Tab). Aber ein **sichtbares "+" kommt zurück**. Das Argument gegen "alles hinter dem Halten der Coach-Pille" ist stärker als das Argument gegen Plus.

### Begründung

1. **Versteckte Gesten sind das Problem, nicht das Plus.** `05-erstnutzer-review.md` sagt es klar: Die zwölf Schnellaktionen liegen hinter dem Halten der Pille, "ein Fremder entdeckt das meiste nur durch Zufall", und der Plan nannte versteckte Gesten für ADHS ausdrücklich schlecht. Ein Plus ist die am besten gelernte Geste der Welt.
2. **Marktbeleg.** Bevel loggt Essen über ein "+" unten rechts (Bevel-Hilfe "How to Log Food"). Oura hat das "+" in der Home-Ansicht für Tag, Notiz und Training (Oura-Blog). Das ist keine Mode, das ist der Standard. Quellen unten.
3. **Der größte Essen-Wunsch bei Bevel ist "weniger Klicks" (2.5k).** Wer schnell loggen will, will einen festen Punkt. Ein versteckter Halte-Weg ist langsamer als ein sichtbarer Tipp.
4. **Maxi hat selbst gezögert, das ist ein Signal.** Früher kam "Mehr Features im Plus-Menü" (F6-08), dann "Plus ist überflüssig". Beides stimmt: Das alte Plus war überfüllt (11 Kacheln, kein Zustand). Der Fehler war das Raster, nicht das Plus.
5. **Es kostet wenig.** Die Aktionen existieren (`QuickAction`, `QuickActionFlow`). Nur der Einstieg ändert sich.

### So würde ich es bauen (klein halten)

- **Ort:** ein "+" rechts in der Coach-Pille (eine Zeile: `✦ Frag den Coach ........ +`). Kein vierter Tab, keine zweite schwebende Fläche. Alternative: oben rechts in der Leiste von Today und Food (Oura-Stil), falls die Pille zu eng wird.
- **Inhalt:** nicht 12 Kacheln, sondern **4 bis 6 Aktionen nach Uhrzeit und Zustand** (morgens Gewicht und Essen, nach dem Training Eiweiß, abends Schlafplan), darunter "Mehr" mit der vollen Liste. Das ist genau die Logik der "Jetzt"-Regeln aus `NextActions`.
- **Das Halten der Pille bleibt** als Abkürzung für Fortgeschrittene, ist aber nicht mehr der einzige Weg.
- **Siri, Aktionstaste und Steuerelemente** laufen unverändert über die App Intents.

### Risiken, ehrlich

- Eine Leiste mit Tab-Zeile, Pille und "+" kann eng werden. Auf dem iPhone prüfen, nicht im Simulator beurteilen (das schreibt auch `02`).
- Wenn "Jetzt" gut wird, braucht es das Plus weniger. Dann ist das Plus der Rückfall für alles, was "Jetzt" nicht vorschlägt.
- Ich habe nicht geprüft, ob Bevel das "+" auf jedem Reiter zeigt (nur die Hilfe-Seite für Essen gelesen). Wasser und Workouts liefen laut Treffern über das Journal, nicht über das Plus. **Unsicher.**

---

## Quellen

Bevel-Feedback-Board (Stimmen, Status; Stand 2. Dezember 2026, gerundet):
- https://feedback.bevel.health/feature-requests (Trending: Recovery-Zeit 4.4k, Wrapped 3.4k, Sync ohne App 3.2k, Naps 2.7k, Daily Steps 2.2k, Claude-Connector 1.5k, Sperrbildschirm-Widget 1.5k)
- https://feedback.bevel.health/feature-requests?sort=top (Top: Supplements 2.9k, Weniger Klicks beim Essen 2.5k, Dynamic Nutrition Goals 2.4k, Integration Yazio/MacroFactor/MFP 1.5k, Web-App 1.5k)
- https://feedback.bevel.health/feature-requests?status=under-review (Hevy 1.0k, Android 960, andere Workout-Apps 403, Smart Scale 99)
- https://feedback.bevel.health/feature-requests?status=in-progress (Claude-Connector, Pausenton 170, Schwimmen 59)
- https://feedback.bevel.health/feature-requests?status=complete (erledigt: Notizen im Strength Builder 513, Workout-Merge 178, Auto-Koffein 75, Jahrestrends 37)
- https://feedback.bevel.health/feature-requests/p/community-section-share-with-friends-family (923 Stimmen, Wünsche zu Freunden)
- https://feedback.bevel.health/feature-requests/p/recovery-time-estimation (4.4k, Kommentar: nur mit Begründung)
- https://feedback.bevel.health/feature-requests/p/sickness-algorithm-detection (899, "Oura warnt vorher")
- https://feedback.bevel.health/feature-requests/p/reduce-clicks-for-adding-food (2.5k)
- https://feedback.bevel.health/feature-requests/p/daily-report (878, erledigt mit Bevel 3.0)
- https://feedback.bevel.health/feature-requests/p/optimize-by-evidence (Self-Lab, 7 Stimmen)
- https://bevel.canny.io/feature-requests/p/supplement-vitamin-tracking (Supplements)
- https://help.bevel.health/en/articles/11247745 (Essen loggen über "+" unten rechts)
- https://www.autonomous.ai/ourblog/bevel-app-review (Bewertungen, nur Überblick)

Andere Apps:
- Oura: https://ouraring.com/blog/new-software-features/ , https://techcrunch.com/2026/05/28/oura-unveils-its-ring-5-with-a-thinner-lighter-design-starting-at-399/ , "+" in Home: https://ouraring.com/blog/?p=928981
- WHOOP: https://www.whoop.com/us/en/press-center/whoop-unveils-5.0-MG/ , https://www.whoop.com/us/en/press-center/whoop-launches-clinician-reviewed-advanced-labs , Widget-Wünsche: https://www.community.whoop.com/t/new-android-widgets/15248.md
- Apple: https://www.macrumors.com/2025/09/15/apple-releases-watchos-26 , https://9to5mac.com/2026/02/05/apple-reportedly-scales-back-plans-for-ai-powered-health-coach/
- MyFitnessPal Winter 2026: https://lite.aol.com/sports/other/story/0022/20260224/9659625.htm , https://fitness-apps-review.pages.dev/blog/myfitnesspal-winter-release-2026
- Athlytic: https://apps.apple.com/us/app/athlytic-ai-fitness-coach/id1543571755
- Gentler Streak: https://apps.apple.com/us/app/gentler-streak-workout-tracker/id1576857102
- Health-Widget-Apps (StandBy, Sperrbildschirm): https://www.makeuseof.com/fitness-lock-screen-widgets-best-iphone/

Offen geblieben: Reddit-Stimmung (gesperrt), WHOOP-2026-Changelog (403), Yazio-Nutzerwünsche (nur Hersteller-Seiten), Oura "Cycle Insights" und "Meals" (nicht in der Ankündigung belegt).
