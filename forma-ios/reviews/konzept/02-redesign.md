# Forma 2.0 · Gesamtkonzept

Stand 1. Dezember 2026 · Autor: Designer-Session (Apple-HI-Niveau, Liquid-Glass-Ära) · Nur Konzept, kein Code geändert.
Zielgruppe dieser Datei: Maxi (Entscheidungen), Architekt (Planung), Bauer/ios-bauer (Umsetzung), Tester.

Lesehinweise
- Pfad: Der Auftrag nannte `Downloads\Forma\forma-ios\...`. Das Repo liegt real unter `Downloads\Forma\Forma\forma-ios\`. Die Datei liegt dort.
- Eine `food-konzept.md` gibt es im Repo nicht. Als Food-Bestand habe ich `.teamarbeit/ergebnis-f7-food.md`, `feedback-maxi-05/06/07.md` und den Code gelesen.
- `forma-ios/DESIGN.md` (Iteration 6) ist veraltet (nennt noch die Tabs Heute/Training/Gesundheit/Coach). Maßgeblich sind `AGENTS.md` (Design-Regeln) und der Code.
- "Gesichert" heißt: im Code gelesen. "Hypothese" heißt: nicht auf dem iPhone geprüft.

---

## 0. Kurzfassung

Forma 2.0 ist kein neuer Anstrich, sondern eine neue Haltung: **Die App hat ein Zuhause (Today), zwei Räume (Food, Health) und einen Gesprächspartner (Coach), der überall erreichbar ist.** Alles andere (Training, Einstellungen, Details) ist Inhalt innerhalb dieser Struktur, kein Menü.

| Heute (Build 5) | Forma 2.0 |
|---|---|
| 4 Tabs + Plus-Tab, Plus-Menü als Raster mit 11 Kacheln | Glas-Dock: Food, "Frag den Coach", Health. Logo = Today. Beim Scrollen schrumpft das Dock zum Logo. Kein Plus. |
| Coach ist ein Tab mit Chat-Seite | Coach ist ein Blatt, das aus dem Dock wächst: Live-Chat mit Streaming, Sprache, Aktionskarten |
| Profil: ein langes Formular, "Design" ca. 470 pt hoch | Einstellungen als Hierarchie mit Live-Vorschau; Darstellung eigene Seite, Bereiche einklappbar |
| Farben: Strain/Sleep teils ignoriert, Recovery nicht wählbar | Vier Rollenfarben (Akzent, Strain, Recovery, Sleep) aus einer Quelle, auch in Widgets |
| Food: viermal neu gebaut, immer Zahl + Liste | Food als Bildtagebuch mit einem einzigen Erfassen-Weg |
| Schlafplan zeigt "–" ohne Bettzeit | Schlafplan rechnet immer (gemessen, geschätzt oder manuell) |

Annahme (so festgeschrieben): **Die Grundfarben bleiben unverändert.** Forma 2.0 ändert Material, Struktur, Typografie, Bewegung, aber keinen Farbwert der Grundpalette (Tabelle in 1.1). Nutzerwahl (Themes, eigene Farben) bleibt ein Überschreiben auf Basis dieser Defaults.

---

## 1. Designprinzipien und Bildsprache

### 1.1 Unveränderte Grundfarben (Quelle: `Design/Theme.swift`, `AppTheme.swift`, `ThemeColors.swift`)

| Rolle | Default | Anmerkung |
|---|---|---|
| Recovery hoch / mittel / niedrig | #16EC06 / #FFDE00 / #FF0026 | Schwellen 67 / 34 bleiben |
| Strain | #0093E7 | Detailseiten nutzen heute fälschlich #66BEF0 (siehe 4b) |
| Sleep | #8E8CFF | |
| Akzent (Standard-Design) | #34D26B | je Design eigener Akzent, bleibt |
| Warnung | #FFB547 | nur wenn wirklich zutreffend |
| Körperalter jünger / älter | #3DDC97 / #FF8A5B | |
| Text | #F5F5F7, 9C9DA1, Weiß 56 %, Weiß 36 % | |
| Hintergrund Standard | #222325 → #161719 → #0D0E0F | 28 Designs bleiben, Karten je Design |

Neu ist nicht die Palette, sondern ihr Einsatz: **Farbe nur mit Bedeutung.** Pro Bildschirm höchstens drei Farben aus der Palette gleichzeitig plus Akzent.

### 1.2 Sieben Prinzipien

1. **Eine Hauptsache pro Moment.** Jeder Bildschirm hat einen Helden (Ring, Orb, Budget, Bild). Alles andere ordnet sich unter.
2. **Welt, Karte, Glas.** Daten liegen auf matten Karten über einer Welt (Hintergrund). Glas ist ausschließlich Bedienung und Status: Dock, Chips, Knöpfe, Eingabefeld. Nie Glas auf Glas, nie Glas hinter Fließtext.
3. **Zahlen sind die Hauptdarsteller.** Große runde Ziffern, Einheit klein und gedämpft, nie ein Rahmen um eine Zahl.
4. **Bewegung hat eine Ursache**: Finger, neue Daten oder Zeit. Nichts bewegt sich "zur Zierde" in Dauerschleife.
5. **Alles ist unterbrechbar.** Jede Bewegung startet vom aktuellen Wert, übernimmt die Geschwindigkeit der Geste und lässt sich mittendrin umkehren.
6. **Weglassen vor Hinzufügen.** Die bestehenden Regeln aus `AGENTS.md` bleiben hart: keine Chevrons, keine Erklärtexte, "Anpassen" unten, Tabs und Ringnamen Englisch, sonst Deutsch.
7. **Ehrlichkeit.** Fehlende Messung bleibt fehlend. Eine Schätzung trägt eine kleine Kennzeichnung (Chip "Basis"), kein Fließtext.

### 1.3 Material und Tiefe (vier Ebenen)

| Ebene | Was | Umsetzung |
|---|---|---|
| L0 Welt | Hintergrund des Designs mit Schein oben | bestehend `ScreenBackground`; neu: Schein wandert beim Scrollen um 30 % der Scrollstrecke nach oben (leichte Parallaxe), bleibt statisch bei "Bewegung reduzieren" |
| L1 Karte | matt, deckend, Radius 24, Innenabstand 20 | `Theme.card`, 0,5-pt-Lichtkante oben (Weiß 8 %), kein Schatten (im Dunkeln wirkt Helligkeit, nicht Schatten) |
| L2 Angehoben | gedrückte oder expandierte Karte, Sheets | `Theme.cardRaised`, Schatten y 12, Unschärfe 32, Schwarz 35 % |
| L3 Glas | Dock, Chips, Eingabefeld, Toolbar-Knöpfe | `glassEffect(.regular)`, interaktive Elemente `.interactive()`. Gruppen in einem `GlassEffectContainer(spacing: 12)`, damit Elemente ineinander übergehen (Morphing über `glassEffectID`) |

Regeln: Glas liegt immer über scrollendem Inhalt, nie über einer anderen Glasfläche. Konzentrische Radien: Innenradius = Außenradius minus Innenabstand (24 außen, 12 innen). Bei "Transparenz reduzieren" wird Glas zu `cardRaised` mit 1-pt-Kontur; bei "Kontrast erhöhen" zusätzlich Kontur Weiß 40 %.

### 1.4 Typografie

Systemschrift (SF Pro), Zahlen SF Rounded mit `monospacedDigit`. Es bleibt bei den vorhandenen Tokens (`Font.forma*`), ergänzt um feste Regeln:

| Rolle | Token (bestehend) | Regel |
|---|---|---|
| Held-Zahl | `formaHero` 64 / `formaDisplay` | Tracking −1,5 %, Leading 1,0; skaliert über `ScaledMetric` (nicht fest) |
| Seitentitel | `formaLargeTitle` | Tracking −0,5 %; kollabiert in die Navigationsleiste |
| Abschnitt | `formaSection` | ein Gewicht (semibold) |
| Text | `formaBody`, `formaRowTitle` | Tracking 0, Leading 1,3 |
| Label | `formaLabel` (GROSSBUCHSTABEN) | Tracking +1,4 pt, nur für Abschnittstitel |
| Einheit | 60 % der Zahl, `textSecondary`, Grundlinie bündig | nie fett |

Pro Bildschirm höchstens zwei Gewichte (regular, semibold). Dynamic Type wird bis Accessibility-Größen getestet; ab dort stapeln Zeilen vertikal (bestehendes Muster in Food und Schlafplan).

### 1.5 Abstand

4-pt-Raster bleibt. Seitenrand 16, Kartenabstand 12 (gleiche Gruppe). **Neu: "Atem"-Regel** zwischen Gruppen 32 statt 12, damit Today nicht wie eine Kachelwand wirkt. Tippziele mindestens 44 pt. Unten Inhalt-Inset 96 pt für das Dock.

### 1.6 Bewegung

Grundsatz (Apple "Designing Fluid Interfaces", Emil Kowalski): Reaktion beim Antippen sofort, Federn statt feste Dauern, Geschwindigkeit der Geste übernehmen, selten Gesehenes darf mehr Bewegung haben als oft Gesehenes.

| Token | SwiftUI | Einsatz |
|---|---|---|
| `press` | Skala 0,97, 120 ms ease-out | jede antippbare Karte/Knopf (besteht: `FormaCardPressStyle`) |
| `move` | `.spring(response: 0.4, dampingFraction: 1.0)` | Umordnen, Verschieben, Dock-Morph (ohne Überschwingen) |
| `sheet` | `.spring(response: 0.3, dampingFraction: 0.8)` | Blätter, nach einer Wischgeste mit Schwung |
| `flow` | `.smooth(duration: 0.45)` | Layoutwechsel, Hero-Kollaps |
| `appear` | bestehend, 40 ms Staffel, max. 8 Stufen | erstes Erscheinen von Karten |
| `number` | `.contentTransition(.numericText)` | alle Zahlen |
| `ring` | easeOut 0,9 s vom letzten Wert | Ringe, nur bei neuen Daten |

Regeln
- Häufige Aktionen (Wasser +250 ml, Satz abhaken) bekommen nur Zahl-Rollen und Haptik, keine Zierbewegung.
- Selten gesehene Momente (Tagesbriefing, Rekord, Wochenrückblick) dürfen Freude zeigen.
- Nichts Dauerlaufendes mit großer Amplitude. Der lebende Health-Age-Kreis bewegt sich klein (unter 2 % Skalierung) und wird bei "Bewegung reduzieren", im Hintergrund und außerhalb des Bildschirms angehalten (besteht in `AgeOrb`).
- "Bewegung reduzieren": Überblenden 150 ms statt Bewegung (besteht in `FormaMotion.calm`).

### 1.7 Haptik

Eine Tabelle, ein Modul (`FormaHaptic`, siehe 5), damit Ton und Gefühl überall gleich sind.

| Ereignis | `sensoryFeedback` |
|---|---|
| Auswahl wechseln (Dock, Design, Zeitraum) | `.selection` |
| Antippen einer Hauptaktion (Senden, Start) | `.impact(weight: .medium)` |
| Erfolg (Mahlzeit gespeichert, Satz fertig, Rekord) | `.success` |
| Zähler hoch/runter (Wasser, Portion) | `.increase` / `.decrease` |
| Raster einrasten (Portion, Rest-Timer) | `.alignment` |
| Warnung (Kalorien über Ziel, Gewicht unplausibel) | `.warning` |
| Coach-Antwort fertig | `.impact(weight: .light)`, einmal, nicht pro Wort |

Haptik und Bild feuern im selben Frame. Keine Haptik bei reinem Scrollen oder bei Datenaktualisierungen.

---

## 2. Navigation: Dock statt Tab-Leiste

### 2.1 Aufbau

```
Zustand A, ausgeklappt (Ruhezustand, am Seitenanfang)
 ┌────┐ ┌──────────────────────────────────────────────┐
 │ ◉  │ │  Food  │   ✦ Frag den Coach      🎙   │ Health │
 └────┘ └──────────────────────────────────────────────┘
 Logo       Glas-Kapsel, 64 pt hoch, drei Felder

Zustand B, eingeklappt (beim Scrollen nach unten)
 ┌────┐
 │ ◉  │            nur das Logo, 52 pt, links unten
 └────┘
```

- **Zwei Reiter**: Food (links), Health (rechts). Beide Symbol plus Name (Englisch).
- **Mitte: "Frag den Coach"**: Eingabekapsel mit Funkel-Symbol, Text und Mikrofon. Sie ist kein Reiter, sondern der Einstieg in den Coach (siehe 3.5). Sie ist das breiteste Feld (ca. 170 von 297 pt bei 393 pt Breite).
- **Logo (Forma-Zeichen) = Today.** Today ist das Zuhause, kein Reiter. Das Logo trägt einen dünnen Bogen (2 pt) in der aktuellen Recovery-Ampelfarbe, der den heutigen Wert zeigt. So lebt das Logo und verbindet Navigation und Daten.
- Auswahl: gewähltes Feld hat gefüllte Glas-Tönung (Akzent 18 %) und fetteren Namen. Auf Today ist weder Food noch Health gewählt; das Logo trägt den Halo.

### 2.2 Zustände und Gesten

| Auslöser | Ergebnis |
|---|---|
| Scrollen nach unten (mehr als 80 pt vom Anfang, Richtungswechsel-Hysterese 12 pt) | Kapsel zieht sich in das Logo zurück (Morph mit `glassEffectID`, `move`-Feder, ca. 350 ms) |
| Scrollen nach oben (ab 12 pt) oder Seitenanfang | Kapsel wächst aus dem Logo, gleiche Feder, gleicher Weg (räumliche Konsistenz) |
| Tipp auf Logo, eingeklappt, auf Food/Health | geht zu Today (Hauptaufgabe des Logos: "Zuhause") |
| Tipp auf Logo, eingeklappt, auf Today | Kapsel klappt aus |
| Tipp auf Logo, ausgeklappt | geht zu Today (auf Today: nichts, nur Haptik `.selection`) |
| Langes Drücken auf Logo | Kontextmenü: Training starten (nächste Routine), Morgenbriefing, Einstellungen |
| Langes Drücken auf Food | Kontextmenü: Essen scannen, Foto, Wasser +250 ml, Fasten starten/beenden |
| Langes Drücken auf Health | Kontextmenü: Stimmung, Atemübung, Schlafplan |
| Tipp auf Mitte | Coach-Blatt öffnet (3.5) |
| Tipp auf Mikrofon | Coach-Blatt öffnet direkt im Sprachmodus |
| Tastatur geöffnet, Training läuft, Vollbild-Blatt | Dock verschwindet (unten wird Platz für Eingabe oder Trainings-Dock) |
| Am unteren Ende (Gummiband) | Dock bleibt im aktuellen Zustand, kein Flackern |

Alle Übergänge sind unterbrechbar: Kehrt der Finger mitten im Einklappen um, folgt die Kapsel sofort (Feder startet vom aktuellen Wert mit der Fingergeschwindigkeit).

### 2.3 Warum eigene Umsetzung (und der native Plan B)

Die System-`TabView` kennt weder ein Mittelfeld noch ein Logo als eingeklappten Zustand. Der native `tabBarMinimizeBehavior(.onScrollDown)` (im Code heute aktiv) minimiert nur auf das gewählte Symbol.

- **Plan A (empfohlen):** eigenes `FormaDock` aus `GlassEffectContainer`, Scroll-Erkennung über `onScrollGeometryChange` (im Code bereits an anderer Stelle im Einsatz, `TodayView`). Inhalt: drei Felder plus Logo-Blase. Seiten wechseln über einen eigenen Container (zwei gleichwertige `NavigationStack`, Zustand bleibt erhalten).
- **Plan B (nativ, weniger Risiko):** `TabView` mit Food und Health; "Frag den Coach" als `tabViewBottomAccessory` (wird beim Minimieren inline neben die Leiste gesetzt). Nachteil: Der Coach sitzt über statt in der Mitte der Leiste, Today ist kein Logo. Nur wählen, wenn Plan A bei Barrierefreiheit oder Stabilität scheitert.

Barrierefreiheit für Plan A: Container-Label "Navigation", jedes Feld als Knopf mit `.isSelected`, Reihenfolge Logo, Food, Coach, Health; Rotor-Eintrag "Bereiche". Kennungen bleiben (`tab.food`, `tab.health`), neu `dock.logo`, `dock.coach`, `dock.mic`.

### 2.4 Das Plus-Menü entfällt (Fehler e)

Befund (gesichert): `PlusMenu.swift` bietet 11 Aktionen. Jede davon gibt es schon an ihrem Ort (Food hat Wasser, Fasten, Gewicht, Plan; Today hat Schlafplan und Wasser; "Coach fragen" ist nun das Dock). Das Menü kostet einen Tab und zwei Tipps und zeigt keinen Zustand.

Ersatz durch fünf Dinge, die wirklich helfen:

1. **Natürliche Eingabe im Coach-Feld.** "2 Eier und Toast", "Wasser 500", "Gewicht 82,4", "Kaffee" werden erkannt und als bestätigbare Karte gezeigt (Speichern, Ändern). Foto und Barcode laufen über die Kamera im selben Feld. Das ersetzt die Erfassen-Kacheln komplett.
2. **"Jetzt"-Streifen auf Today** (3.1): ein bis drei zeitlich passende Aktionen (morgens Gewicht, mittags Essen, abends Wind-down, nach dem Training Eiweiß). Regeln statt Zufall, testbar.
3. **Kontextmenüs am Dock** (2.2): Haptic-Touch-Schnellaktionen für Food, Health und Logo.
4. **Aktionen wohnen im Kontext**: Wasser und Fasten in Food, Atmung im Stress-Detail, Schlafplan im Sleep-Detail, Training als Today-Karte.
5. **System-Eingänge**: Aktionstaste, Sperrbildschirm-Steuerelemente, Siri-Kurzbefehle und Widgets laufen weiter über die bestehenden App Intents (`PlusAction` wird zu `QuickAction` umbenannt, Fälle `scan` und `quickTraining` bleiben, weil Siri sie nutzt).

Hinweis zu Maxis früherem Wunsch "Mehr Features im Plus-Menü" (F6-08): Die Funktionen bleiben erhalten und wandern an die obigen Orte. Der jüngere Auftrag (Plus ist überflüssig) hat Vorrang.

---

## 3. Bildschirme

Gemeinsame Muster, auf die jeder Bildschirm zurückgreift:
- **Kopf-Kollaps:** Der Held (Ringe, Orb, Budget) schrumpft beim Scrollen per `matchedGeometryEffect` in die Navigationsleiste und wird dort zur Mini-Version. Eine Geste, ein Verhalten, überall gleich.
- **Anpassen unten:** am Seitenende Hochziehen füllt einen Kreis, dann öffnet der Bearbeitungsmodus (besteht, F7-07: `PullToEditControl`).
- **Profilknopf** oben rechts auf jedem Hauptbildschirm öffnet die Einstellungen.
- **Lade- und Leerzustand:** Zahl "–" und gedimmter Wert von gestern, kein gelbes Banner (F5-16). Ein Hinweis erscheint nur bei echtem Problem.

### 3.1 Today

**Zweck:** In drei Sekunden: Wie bin ich aufgestellt, und was tue ich als Nächstes?

**Aufbau (oben nach unten)**
1. Kopf: Recovery groß in der Mitte, Strain und Sleep als Seitenkapseln (besteht; Wahl "3 Ringe" bleibt).
2. Coach-Zeile: ein Satz (`CoachEngine.dailyLine`), ruhig, ohne Karte.
3. **"Jetzt"-Streifen** (neu): eine Zeile mit bis zu drei Chips (Glas), horizontal wischbar.
4. **Tagesfluss** (neu): ein 24-Stunden-Band mit Schlafblock, Training, Mahlzeiten und Stressspitzen als Marken.
5. Kacheln: Health Monitor (sechs Vitalwerte in einer Reihe), Stress, Energie, Schritte, Food heute, Training "Als Nächstes", Schlafplan, Wasser. Standard sind sieben Kacheln, der Rest über "Anpassen".
6. "Anpassen" unten.

**Drei Kernideen**
1. **Tagesfluss statt Kachelwand.** Ein Band erzählt den ganzen Tag. Tippen auf eine Marke öffnet das passende Detail. Es ersetzt mehrere Einzelkacheln.
2. **"Jetzt" ersetzt das Plus-Menü.** Aktionen entstehen aus Zeit und Zustand, nicht aus einem festen Raster. Beispiel 22:10 mit Bettzeit 22:40: "Bettzeit in 30 Min" mit Knopf "Wind-down".
3. **Eine Farbe pro Kachel, ein Wert, ein Bild.** Jede Kachel zeigt eine Zahl und höchstens eine Grafik (Maxi: einheitlicher Farbhauch, F6-01, F7-04).

**Bewegung**
- Ringe laufen gestaffelt (Recovery, Strain, Sleep) vom letzten Wert hoch, nur bei neuen Daten.
- Scrollen: Kopf-Kollaps zu drei Mini-Ringen in der Navigationsleiste; der Schein oben wandert leicht mit.
- Karten erscheinen mit `appear`, Drücken mit `press`, Zahlen rollen.
- Ziehen zum Aktualisieren: Recovery-Ring pulsiert einmal, wenn neue Daten da sind.

### 3.2 Food

**Zweck:** Festhalten, was ich gegessen habe (so schnell wie möglich) und sehen, wie ich heute stehe.

**Warum Maxi Food seit Wochen nicht gefällt (Hypothese, aus dem Verlauf gelesen):** Food wurde mindestens viermal neu gebaut (Codex-Food, YAZIO-Entwurf, F5-07/F6-05, F7-05; Ergebnisdateien in `.teamarbeit/`). Jedes Mal wurden dieselben Zutaten umgestellt: eine große Zahl, ein Balken, eine Liste, Fußzeile mit Symbolen. Das Ergebnis ist typografisch sauber, aber **es zeigt kein Essen**. Es sieht aus wie Health mit anderer Überschrift: grau, tabellarisch, ohne Wärme, ohne Bilder. Dazu liegt das Wichtigste (Erfassen) hinter einem Knopf, und Plan, Einkauf und Wasser sind kleine Symbole am Ende. Die Neuentwürfe haben also die Optik verändert, nicht die Idee. Das Konzept ändert deshalb die Idee.

**Neue Idee: Food ist ein Bildtagebuch, kein Zahlenblatt.**

```
 ┌─────────────────────────────────────┐
 │  1.240 kcal übrig      P ● K ● F ●  │  Budget-Leiste, angeheftet (Glas)
 ├─────────────────────────────────────┤
 │ Was hast du gegessen?  📷  ▥  🎙   │  Eingabefeld = einziger Erfassen-Weg
 ├─────────────────────────────────────┤
 │ ┌───────────────────────────────┐   │
 │ │   [Foto Frühstück]            │   │  Mahlzeitkarte, 16:10, Foto als Hintergrund
 │ │   Haferflocken, Beeren   380  │   │
 │ └───────────────────────────────┘   │
 │ ┌───────────────────────────────┐   │
 │ │   Mittag · Vorschlag vom Coach│   │  Geisterkarte (gestrichelt), Tipp = loggen
 │ └───────────────────────────────┘   │
 │  Rhythmus:  💧 4/8   ⏱ Fasten 13:20 │  schmales Band
 │  Woche · • • ◦ • • • ◦              │
 │              Anpassen               │
 └─────────────────────────────────────┘
```

**Aufbau**
1. **Budget-Leiste** (angeheftet unter der Navigationsleiste): "kcal übrig" als Zahl, drei Punkte für Protein/Kohlenhydrate/Fett mit Füllung. Sie bleibt beim Scrollen sichtbar und wird zur Kapsel (Kopf-Kollaps).
2. **Eingabefeld "Was hast du gegessen?"**: Text, Foto, Barcode, Sprache in einem. Ergebnis erscheint als Mahlzeitkarte.
3. **Mahlzeitkarten** (Frühstück, Mittag, Abend, Snack; bei "Eine Mahlzeit pro Tag" nur eine große Karte). Hintergrund ist das Foto der Mahlzeit; ohne Foto die Produktabbildung (falls vorhanden) oder ein ruhiger Verlauf in der Farbe der Mahlzeit.
4. **Geisterkarten** für geplante Gerichte des Coaches: ein Tipp trägt sie als gegessen ein.
5. **Rhythmus-Band:** Wasser (Tropfen, Tippen +250 ml) und Fasten (Zeitleiste) in einer Zeile.
6. **Woche** als Punktzeile; Plan und Einkaufsliste hinter "Anpassen" und im Coach ("Plane meine Woche").

**Drei Kernideen**
1. **Das Essen ist die Oberfläche.** Die Farbe des Kopfscheins kommt aus dem Foto der letzten Mahlzeit (dominante Farbe, auf 11 % Deckkraft). Food fühlt sich dadurch anders an als Health, ohne neue Grundfarbe.
2. **Ein Weg zum Erfassen.** Das Feld oben ersetzt Erfassen-Knopf, Plus-Kacheln und Suchblatt. Nach dem Speichern zeigt ein **Portionsregler** (0,5 bis 2 Portionen, Rasten mit Haptik) das Ergebnis live in der Budget-Leiste.
3. **Der Coach plant, du tippst nur.** Geisterkarten aus Coach-Plan und "Wie gestern"-Chips; bei "Eine Mahlzeit" zeigt die Karte direkt das Budget der einen Mahlzeit (Kalorien, Protein).

**Bewegung**
- Neue Mahlzeit: Das Foto fliegt vom Eingabefeld in den Platz der Karte (`matchedGeometryEffect`), die Zahl rollt, die Budget-Leiste füllt mit `move`-Feder.
- Wischen löscht (mit Rückgängig-Leiste), langes Drücken öffnet Menü, Karte ziehen verschiebt zwischen Mahlzeiten.
- Wasser tippen: Tropfen füllt sich, Zahl rollt, `.increase`. Keine weitere Animation (häufige Aktion).
- Über dem Ziel: Budget-Leiste färbt sich in `Theme.older`, `.warning`-Haptik einmalig.

**Prüfkriterien (statt Geschmack):** (a) Auf einen Blick zu sehen, was heute gegessen wurde (Bilder). (b) Verbleibendes Budget immer sichtbar. (c) Logging in höchstens zwei Tipps oder einem Satz. Maxi prüft diese drei Punkte nach der ersten Version; wenn "gefällt nicht" bleibt, fragen wir **nach dem Grund** (siehe Offene Fragen), statt wieder umzuräumen.

### 3.3 Health

**Zweck:** Wie alt ist mein Körper, was zieht Jahre ab oder legt sie drauf, und wie stehen meine Vitalwerte?

**Aufbau**
1. **Health Age als lebender Orb** (Partikelkreis, besteht in `HealthAgeOrb.swift`, `OrbMotion.swift`).
2. **Überblick** direkt darunter: Jahre-Chips (plus/minus je Faktor), sortiert nach Wirkung (F7-06). Tippen aufs Alter öffnet die Details (Zoom-Übergang besteht).
3. **Vitalwerte in einer Reihe:** sechs Kapseln mit senkrechtem Balken (Atmung, Ruhepuls, HRV, SpO₂, Hauttemperatur, Schlaf); Layout nur im Bearbeitungsmodus umschaltbar (F6-02).
4. Biomarker und Trends (Zeitraum W, M, 6M, Liste "Einzelwerte").
5. "Anpassen" unten.

**Drei Kernideen**
1. **Der Orb lebt mit der Handbewegung.** Mehrere Partikelschichten mit unterschiedlicher Parallaxe (Tiefe) folgen der Neigung des Geräts (CoreMotion). Berührt der Finger den Orb, weichen Partikel aus und federn zurück (direkte Manipulation). Farbe nach Stimmung (jünger #3DDC97-Familie, älter warm, bestehende `OrbMood`).
2. **Jahre-Waage statt Erklärtext.** Faktoren stehen als +/- Jahre mit kleinem Balken; Tippen auf einen Faktor springt zum passenden Vitalwert. "Was wäre wenn" (besteht: `HealthAgeWhatIf`) als Regler auf derselben Seite.
3. **Sechs Kapseln, ein Blick.** Jede Kapsel zeigt Wert, Einheit, Normalbereich als Balkenhintergrund; Farbe nur bei Abweichung.

**Bewegung**
- Orb: Neigung folgt über Feder (Dämpfung 1,0, `response` 0,4). Ruheatmung unter 2 % Skalierung, kein Rhythmus nahe 0,2 Hz mit großer Amplitude (Schwindel-Regel aus Apples Barrierefreiheitsrichtlinien). Pausiert bei Hintergrund, "Bewegung reduzieren" und außerhalb des Bildschirms.
- Alterszahl rollt, wenn sich das Health Age ändert; Chips erscheinen gestaffelt aus dem Orb.
- Scrollen: Orb schrumpft zu einer kleinen Kugel in der Navigationsleiste (Kopf-Kollaps).
- Haptik: weiches Antippen am Alter; Neigen selbst ohne Haptik.

### 3.4 Training

**Zweck:** Das nächste Training starten, ohne zu suchen; während des Trainings nichts im Weg haben; danach den Fortschritt sehen.

**Zugang (Training ist kein Reiter mehr):** Today-Karte "Als Nächstes" (Routine plus Start), Logo-Kontextmenü "Training starten", Coach ("Starte meinen Push-Tag"), Siri. Die Trainingsseite selbst wird aus dieser Karte geöffnet (Zoom-Übergang).

**Aufbau**
1. **Held: nächstes Training.** Routinenname, Muskel-Vorschau (`MuscleMap`), geschätzte Dauer, Coach-Hinweis aus Recovery (z. B. "Beine erholt, 87 %"), Knopf "Start" (Glas prominent).
2. **Muskelkarte:** Erholung und Belastung je Muskel; Tippen listet passende Übungen.
3. **Routinen** als horizontales Karussell; **Verlauf** als Kalender-Heatmap; **Bibliothek**.
4. **Live-Training** (Vollbild): Trainings-Dock unten mit Glas, große Eingabe für Gewicht und Wiederholungen, Rest-Timer als Ring. Dock der App ist währenddessen ausgeblendet.

**Drei Kernideen**
1. **Die Muskelkarte ist Navigation**, nicht Deko: antippen, filtern, starten.
2. **Satz mit dem Daumen:** Gewicht und Wiederholungen über große Rädchen mit Rast-Haptik; Geisterwerte "wie letztes Mal"; ein Tipp "Satz fertig".
3. **Der Coach passt an, du entscheidest:** "Heute Gewichte minus 5 %" erscheint als Karte mit Annehmen/Ignorieren (die Routine bleibt unverändert, wie in den bestehenden Regeln).

**Bewegung**
- Satz fertig: Häkchen zeichnet sich, Rest-Ring läuft ab, `.success`; Rekord (selten): kurzer goldener Schimmer und `.success`, sonst nichts.
- Start: Held-Karte dehnt sich zum Vollbild (Zoom von der Karte aus, gleicher Weg zurück).
- Rest-Timer zusätzlich in der Live Activity (besteht).

### 3.5 Coach

**Zweck:** Fragen stellen, Dinge erledigen (loggen, planen, anpassen) und mit Daten antworten, in Text und Sprache, überall in der App.

**Zugang:** Mitte des Docks. Tippen lässt die Kapsel zum Blatt wachsen (Morph); Mikrofon öffnet den Sprachmodus. Das Blatt kennt die Seite dahinter und zeigt einen Kontext-Chip ("Sleep, letzte Nacht"), der entfernbar ist.

```
 ┌─────────────────────────────────────┐
 │  Coach              Verlauf   ✕     │
 │  [Kontext: Sleep, letzte Nacht ×]   │
 │                                     │
 │                  Wie war mein Schlaf?  (Du, rechts, Karte)
 │  Du hast 6:48 h geschlafen …        (Coach: Text ohne Blase,
 │  ┌─────────────────────────┐         streamt Wort für Wort)
 │  │ Schlaf  76   ▂▅▇▆▃      │         Antwortkarte mit Daten
 │  └─────────────────────────┘
 │  ┌─────────────────────────┐
 │  │ Frühstück speichern?    │         Aktionskarte
 │  │ 2 Eier, Toast · 380 kcal│
 │  │ [Speichern] [Ändern]    │
 │  └─────────────────────────┘
 │ ┌─────────────────────────────────┐ │
 │ │ +  Frag den Coach…      🎙  ➤   │ │  Eingabe (Glas), setzt Dock fort
 │ └─────────────────────────────────┘ │
 └─────────────────────────────────────┘
```

**Aufbau**
1. Nachrichtenstrom: Coach-Text ohne Blase, volle Breite (wie ChatGPT), eigene Nachrichten als Karte (`cardRaised`) rechts.
2. **Antwortkarten** aus strukturierten Ergebnissen: Mini-Ring, Diagramm, Mahlzeit, Training.
3. **Aktionskarten** (bestätigbar): Coach schlägt vor, Maxi bestätigt. Nichts wird ohne Tipp gespeichert.
4. Eingabe: Plus (Foto, Kamera, Datei), Mehrzeilen-Textfeld, Mikrofon, Senden. Sendeknopf erscheint erst bei Text.
5. **Sprachmodus** (Vollbild): ein Orb (gleiche Partikelsprache wie Health Age, aber abstrakt, kein Maskottchen: Lumo bleibt entfernt) mit vier Zuständen: Zuhören (Orb folgt der Lautstärke), Denken (langsame Drehung), Sprechen (Orb pulsiert mit der Ausgabe), Ruhe. Live-Untertitel darunter, abschaltbar. Unterbrechen durch Sprechen oder Tippen.
6. Verlauf und "Das weiß ich über dich" (Coach-Gedächtnis, besteht: `CoachMemory`, `CoachHistoryViews`), in Einstellungen → Coach bearbeitbar.

**Drei Kernideen**
1. **Der Coach handelt, Maxi bestätigt.** Aktionskarten für Loggen, Plan ändern, Timer, Training anpassen. Das ist der Ersatz des Plus-Menüs.
2. **Wirklich live:** Antwort streamt, kein Springen des Layouts (Zeile wächst nach unten, Scrollposition bleibt am Ende haften, solange man nicht selbst hochgescrollt hat). Sprache in beide Richtungen mit Unterbrechung.
3. **Weiß, wo du bist:** Kontext-Chip, passende Starter-Vorschläge je Seite (auf Food: "Was esse ich heute Abend?", auf Sleep: "Warum war meine HRV niedrig?").

**Bewegung**
- Öffnen: Dock-Kapsel wächst nach oben zum Blatt (`sheet`-Feder, Hintergrund dimmt und rückt leicht zurück); Schließen auf demselben Weg, auch per Abwärtswischen mit Schwung.
- Senden: Nachricht gleitet in den Strom, Eingabe leert sich; "Coach denkt" als Schimmer-Text, nicht als springende Punkte.
- Haptik: Senden `.impact(.medium)`, Antwort fertig `.impact(.light)`, Sprachstart `.impact(.medium)`, Sprachende `.selection`.

**Technische Randbedingungen (zu prüfen, vom Architekten):** Streaming über die vorhandenen Anbieter (`CoachProviders.swift`, Anthropic mit OpenAI-Rückfall); Spracherkennung auf dem Gerät (Speech-Framework in iOS 26, laut meinem Wissen `SpeechAnalyzer`, Rückfall `SFSpeechRecognizer`; vor Bau gegen die Apple-Doku verifizieren); Sprachausgabe `AVSpeechSynthesizer` oder Anbieter-Stimme. Zustimmungsdialog für externe Dienste bleibt (besteht). Die Session `forma-coach` baut den Coach parallel: **Dateibesitz in CoachView, CoachProviders, CoachEngine klären, bevor jemand dort umbaut.**

### 3.6 Einstellungen

**Zweck:** Alles Einstellbare an einem Ort, kurz, durchsuchbar, ohne Wand.

**Aufbau:** Das heutige "Profil" (eine lange `Form`) wird eine Hierarchie. Startseite zeigt Foto und Name oben, ein Suchfeld, dann nur acht Zeilen mit je einer Vorschauzeile:

| Zeile | Vorschau (rechts, gedämpft) | Inhalt (Unterseite) |
|---|---|---|
| Darstellung | Farbpunkt + "Graphit" | Design, Farben (4.1) |
| Datenquellen | "Google Health, vor 4 Min" | Verbindung, Abruf, Fehler nur wenn real |
| Mitteilungen | "3 aktiv" | Coach am Morgen, Bettzeit, Werte in Mitteilung |
| Coach | "Claude" | Anbieter, Gedächtnis, Verlauf, Stimme |
| Food & Ziele | "OMAD · 2.100 kcal" | Mahlzeiten pro Tag, Ziele, Wasser, Einheiten |
| Training & Schlaf | "Weckzeit 06:55" | Routinen, Schlafbedarf, Weckzeiten |
| Allgemein | "Montag" | Wochenstart, Einheiten, Sprache, Haptik, Bewegung |
| Datenschutz & Daten | | Freigaben widerrufen, Export, Löschen, Version |

**Drei Kernideen**
1. **Hierarchie mit Vorschauzeile** statt Endlos-Formular: man sieht, was eingestellt ist, ohne zu öffnen.
2. **Darstellung mit Live-Vorschau** (4.1): oben eine Miniatur von Today in den echten Farben.
3. **Suche** über alle Einstellungen (nach Titel und Stichwörtern) mit Sprung zur Zeile.

**Bewegung:** Standard-Push mit Wischen vom Rand zurück; Vorschau-Kopf animiert beim Farbwechsel (Ringe laufen kurz zum neuen Ton über, 350 ms); Einklappen mit `flow`. Haptik `.selection` bei Auswahl.

---

## 4. Konkrete Fehler und ihre Lösung

### 4a. "Design" in den Einstellungen ist riesig und nicht einklappbar

Ursache (gesichert): In `ProfileView.swift` (Zeilen 49 bis 56) steht in einer `Form` eine `Section` mit `ThemePicker()` (28 Designs als horizontale Kacheln, je 76 × 92 pt plus Titel) und darunter `ThemeColorPicker()` (Vorschau, drei Farbreihen zu je 12 Punkten plus eigene Farbe, Zurücksetzen). Rechnerisch ca. 470 pt, mehr als die halbe Bildschirmhöhe, in einer festen `Section` ohne Einklappen.

Lösung
1. In der Startseite bleibt **eine Zeile** "Darstellung" (Vorschau: Farbpunkt und Designname). Die Wand verschwindet.
2. Unterseite **Darstellung** mit festem Vorschaukopf (ca. 200 pt): Miniatur von Today mit drei Ringen, einer Kachel und dem Dock, live in den gewählten Farben.
3. Darunter drei **einklappbare Bereiche** (`FormaDisclosure`, Zustand wird gemerkt, Standard: Design offen, Rest zu):
   - **Design:** Raster mit vier Spalten, gruppiert in "Klassisch" (Standard, Schwarz, Graphit, Schiefer, Blau, Bordeaux), "Farbig", "Verläufe". Zuerst acht sichtbar, "Alle 28" erweitert.
   - **Farben:** vier Zeilen (Akzent, Strain, Recovery, Sleep), jede 44 pt hoch mit Farbpunkt. Tippen öffnet eine kompakte Palette (Popover) mit 12 Farben und "Eigene". Eine Zeile statt 13 Punkten.
   - **Hintergrund:** Schein an/aus, Intensität.
4. "Zurücksetzen" als Zeile am Ende. Alle Änderungen gelten sofort, kein Speichern-Knopf.

### 4b. Strain und Recovery lassen sich farblich nicht anpassen

Zwei getrennte Ursachen (gesichert):
1. **Strain wird nicht überall übernommen.** `DashboardRing.tint(kind: .strain, ...)` in `Design/DashboardComponents.swift` (Zeile 200) liefert fest `#66BEF0`. Das ist weder der Default (`#0093E7`) noch die Nutzerwahl (`Theme.strain`). Betroffen: `RingDetailView` (Ringseite, Verlauf), `TodayInsightDetails`, `WeeklyRecap`. Der Today-Kopf nutzt dagegen `Theme.strain` (`TodayView` Zeile 360). Ergebnis: Auf Today ändert sich die Farbe, in den Details nicht. Das sieht aus wie "geht nicht".
2. **Recovery ist nicht wählbar, nur Strain und Sleep.** `ThemeOverrides` kennt nur `accent`, `strain`, `sleep`. Die Recovery-Ampel ist laut Kommentar "bewusst nicht dabei" und zusätzlich in Widgets fest verdrahtet (`HealthWidgets/WidgetStyle.swift:35`, `DayWidgets.swift:345`, `WeekWidget.swift:183`). Die Zeile "Sleep" wirkt für Nutzer wie "Erholung".

Lösung
- **Eine Quelle:** `ColorRoles` (neu) mit `accent`, `strain`, `recovery` (Ampel aus drei Farben), `sleep`. `ThemeStore` löst sie auf, App und Widgets lesen dieselbe Struktur (`WidgetPalette` wird um Recovery erweitert).
- **Recovery als Ampel-Satz:** Auswahl "Klassisch (Grün, Gelb, Rot)" (Default, unverändert), "Farbenblind-freundlich" (Blau, Gelb, Orange), "Einfarbig (drei Helligkeitsstufen)" und "Eigene" (drei Punkte). Vor dem Speichern prüft die vorhandene Kontrastfunktion (`ThemeOverrides.contrast`), ob die drei Stufen unterscheidbar bleiben, sonst kleine Meldung am Punkt.
- `DashboardRing.tint` liest `ColorRoles`; die Strain-Farbe der Details gleicht sich an den Default `#0093E7` an (Test `F7ThemeTests` bleibt gültig).
- **Absicherung:** Ein CI-Check (Skript, `grep`) schlägt fehl, wenn Rollenfarbwerte (`0x66BEF0`, `0x0093E7`, `0x8E8CFF`, `0x16EC06`, `0xFFDE00`, `0xFF0026`) außerhalb von `Design/Theme*`, `Shared/WidgetPalette.swift` und Tests vorkommen. Damit kehrt der Fehler nicht zurück.

### 4c. "Schlafplan nicht verfügbar"

Wahrscheinliche Ursache (aus dem Code gelesen, nicht auf dem iPhone bestätigt): Die Bettzeit entsteht nur, wenn `hub.measuredSleepNeed` einen Wert liefert. Das ist `CoachEngine.measuredSleepNeed(...)` (`Features/Coach/CoachEngine.swift` Zeile 76) und gibt `nil` zurück, wenn

- `strainAvailable` falsch ist, also **heute** weder aktive Energie noch ein Training vorliegt (`DataHub.availability.strain`), oder
- in den letzten sieben Tagen weniger als vier Nächte mit Schlafdaten da sind (`ScoreEngine.hasSleepHistory`), oder
- die Schlafschuld außerhalb 0 bis 7 Tage liegt.

Bei `nil` liefert `SleepPlanner.makeWindow` `nil`, die Karte zeigt "–" und der Sprachtext sagt "Keine Bettzeit berechnet"; zusätzlich entfernt `CoachNotifier` (Zeile 153) die Bettzeit-Erinnerung. Gerade mit dem unvollständigen Google-Import (siehe Feedback F5-16: aktive Energie, Ruhepuls, Schlaf, Trainings fehlten) und morgens, bevor es Aktivität gibt, trifft das zu. Die Weckzeit hat der Nutzer selbst gesetzt, die Bettzeit hängt aber an Daten, die für den Plan nicht nötig sind.

Lösung (Konzept)
1. **Der Plan rechnet immer.** Dreistufig: **gemessen** (alle Daten da), **geschätzt** (Basisbedarf 7:45 h aus `ScoreEngine.sleepNeed(base:)`, Strain 0, wenn heutige Aktivität fehlt), **manuell** (Einstellungen → Training & Schlaf → Schlafbedarf). Der Bedarf braucht keine Tagesaktivität mehr; fehlende Strain-Daten zählen als 0.
2. **Ehrlichkeit statt Lücke:** Bei Stufe 2 oder 3 trägt die Karte einen kleinen Chip "Basis" bzw. "Manuell", ohne Fließtext. Nur Stufe 1 trägt keine Kennzeichnung.
3. **Erinnerung bleibt:** `CoachNotifier` entfernt die Bettzeit-Erinnerung nicht mehr bei fehlenden Messdaten, sondern nutzt die Stufe.
4. **Ort:** Der Schlafplan wohnt im Sleep-Detail und als Today-Kachel, nicht in den Einstellungen (F5-14). Die Weckzeiten sind weiter im Plan bearbeitbar.
5. **Tests:** `Runde12SleepPlanTests` erwartet heute `nil` in den Fällen ohne Daten; diese Fälle ändern sich bewusst (Maxis Wunsch), im Commit nennen.

### 4d. Food gefällt Maxi seit Wochen nicht

Siehe 3.2. Kurz: andere Idee statt noch einer Optik, nämlich Bildtagebuch, ein Erfassen-Weg, Coach-Plan als Geisterkarten, Budget immer sichtbar. Dazu drei messbare Prüfkriterien und die Rückfrage nach dem **Grund**, falls es wieder nicht gefällt. Technische Voraussetzung: `FoodEntry` hat heute kein Bildfeld (nur `productSnapshot: Data?`); ein optionales `photoFile` ist eine leichte SwiftData-Migration.

### 4e. Das Plus-Menü ist überflüssig

Siehe 2.4. Plus entfällt, Ersatz sind natürliche Eingabe im Coach, "Jetzt"-Streifen auf Today, Kontextmenüs am Dock, Aktionen im Kontext und System-Eingänge.

---

## 5. Komponenten-Katalog

"Neu" heißt: gibt es nicht. "Umbau" heißt: gibt es, wird zusammengeführt oder erweitert.

**Fundament**
| Komponente | Status | Zweck |
|---|---|---|
| `ColorRoles` | neu | Rollenfarben (Akzent, Strain, Recovery-Ampel, Sleep), eine Quelle für App und Widgets |
| `FormaSurface` (`.formaCard()`, `.formaRaised()`, `.formaGlass()`) | Umbau | ersetzt `Plate`, `WidgetCard`, `DashboardCard` (drei fast gleiche Karten in `Components.swift`, `DashboardComponents.swift`) |
| `FormaMotion` Tokens (`press`, `move`, `sheet`, `flow`) | Umbau | `Motion.swift` erweitern |
| `FormaHaptic` | neu | eine Tabelle für alle `sensoryFeedback` |
| Typografie-Regeln | Umbau | `Theme.swift` Tracking/Leading ergänzen |

**Navigation und Layout**
| Komponente | Status | Zweck |
|---|---|---|
| `FormaDock` (+ `DockLogoButton`, `DockCoachCapsule`, `DockSegment`) | neu | Dock mit Morph |
| `ScrollCollapse` (Modifier `.dockCollapses()`) | neu | Scrollrichtung mit Hysterese erkennen, ein Zustand für Dock und Kopf |
| `HeroCollapse` | neu | Held schrumpft in die Navigationsleiste (Ringe, Orb, Budget) |
| `FormaDisclosure` | neu | einklappbarer Bereich mit gemerktem Zustand |
| `FormaRow` / `SettingsRow` | Umbau | eine Zeile mit Titel, Vorschau, optionalem Schalter |
| `NextActionStrip` | neu | "Jetzt"-Chips, Regeln testbar |
| `TileStack` und `InlineTileStack` | Umbau | zwei Implementierungen zu einer zusammenführen (`Design/Tiles.swift`, `InlineTileStack.swift`) |
| `PullToEditControl` | besteht | "Anpassen" per Hochziehen |

**Daten und Grafik**
| Komponente | Status | Zweck |
|---|---|---|
| `RingView`, `TripleRing`, `MiniRing` | Umbau | Ring plus Mini-Version für Kopf-Kollaps |
| `VitalBar` / `VitalRow` | Umbau | sechs Kapseln in einer Reihe (aus `HealthMonitor.swift`) |
| `DayRiver` (Tagesfluss) | neu | 24-h-Band mit Marken |
| `BudgetStrip` | neu | Food: kcal übrig und drei Makropunkte, angeheftet |
| `MetricScale`, `Sparkline`, `DayBars` | besteht | Skala und Verläufe |

**Orb und Coach**
| Komponente | Status | Zweck |
|---|---|---|
| `OrbEngine` | Umbau | gemeinsamer Partikelkern aus `AgeOrb`/`OrbMotion`; Modi `age`, `voice` |
| `ChatStream`, `MessageView` | neu | Streaming-Nachrichten ohne Layoutsprung |
| `ActionCard` | neu | bestätigbare Aktionen (Mahlzeit, Plan, Timer, Training) |
| `AnswerCard` | neu | Mini-Ring, Diagramm, Mahlzeit im Chat |
| `Composer` | neu | Mehrzeilenfeld, Foto, Mikrofon, Senden; teilt Optik mit Dock-Kapsel |
| `ContextChip` | neu | aktuelle Seite als Kontext |
| `VoiceSession` | neu | Aufnahme, Erkennung, Sprachausgabe, Unterbrechen |

**Food**
| Komponente | Status | Zweck |
|---|---|---|
| `MealCard` | neu | Foto-Karte einer Mahlzeit, mit Geisterzustand |
| `CaptureField` | neu | Text, Foto, Barcode, Sprache in einem |
| `PortionSlider` | neu | Portionen 0,5 bis 2 mit Rasten |
| `RhythmBand` | neu | Wasser und Fasten in einer Zeile |

**Einstellungen und Rückmeldung**
| Komponente | Status | Zweck |
|---|---|---|
| `ThemePreviewHeader` | neu | Today-Miniatur in echten Farben |
| `SwatchRow`, `ColorRolePicker` | Umbau | ersetzt `ThemeColorPicker` |
| `ThemeGrid` | Umbau | ersetzt `ThemePicker` (Raster, gruppiert) |
| `UndoBar` | neu | Rückgängig nach Löschen oder Speichern |
| `StatusNote` | Umbau | gelbe Hinweise nur bei echtem Problem |
| `SampleDataBadge` | besteht | nur für Vorschau und CI |

---

## 6. Was im Code dafür umgebaut werden muss (nach Bereichen)

Aufwand: S = unter 1 Tag, M = 1 bis 3 Tage, L = mehr. Pfade relativ zu `forma-ios/`. Kein Xcode unter Windows: jede Phase endet mit CI-Lauf (`forma-ios.yml`), Definition und erster Aufruf eines neuen Members im selben Commit.

**A. Design-System (Fundament) · M**
- `Forma/Design/Theme.swift`, `ThemeColors.swift`, `AppTheme.swift` (465 Zeilen, Tabellen in eigene Datei `ThemeCatalog.swift` auslagern), `Motion.swift`; neu `ColorRoles.swift`, `FormaHaptic.swift`, `FormaSurface.swift`.
- `Components.swift`, `DashboardComponents.swift`: drei Kartentypen zusammenführen.
- Tests: `F7ThemeTests`, `Runde11DesignRestTests` anpassen; neu: Rollen-Auflösung, Ampel-Kontrast, CI-Grep gegen Hex-Rollenfarben.

**B. Schnelle Fehlerkorrekturen (unabhängig, sofort möglich) · S**
- 4b: `DashboardComponents.swift` Zeile 200 auf `Theme.strain`; Test.
- 4c: `CoachEngine.measuredSleepNeed`, `SleepPlanner`, `SleepPlanCard`/`SleepPlanView`, `CoachNotifier`, `DataHub.measuredSleepNeed`; `Runde12SleepPlanTests` anpassen.

**C. Navigation und Dock · L**
- `Forma/App/FormaApp.swift` (`RootView`: `TabView` ersetzen), `AppState.swift` (`AppTab` auf Food/Health plus Zuhause; `showPlus` entfernen; `coachPresented` neu), `TodayView.swift` (`canOpenMorningBriefing` nutzt `showPlus`), sechs Stellen mit `selectedTab` prüfen (Einstiegsanimationen in Today/Food).
- `Features/Plus/*` (`PlusMenu.swift`, `PlusEntrySheets.swift`, `CoachPhotos.swift`): Menü und `plusFlow` löschen; `PlusAction` zu `QuickAction` umbenennen (Siri, Steuerelement); Erfassen-Sheets gehen in `CaptureField` und Coach-Karten auf.
- Tests: `F6PlusTests`, `PlusCoachTests`, `ScreenTour.swift` (Kennung `tab.plus`, `tab.food`) anpassen; neue Kennungen `dock.*`.
- Risiko: Barrierefreiheit der eigenen Leiste, Tastatur, Live-Training (Dock ausblenden), Zustandserhalt beim Wechsel.

**D. Today · M**
- `TodayView.swift` (Kopf-Kollaps), `TodayTiles.swift`, `SmartTiles.swift`, `SmartTileLogic.swift`; neu `NextActions.swift` (Regeln, testbar) und `DayRiver.swift` (nutzt `HourlyMetrics`, `DaySignals`); Standardliste der Kacheln reduzieren (neuer Speicherschlüssel `forma.tiles.today.v3` mit Migration).

**E. Food · L**
- Neu: `FoodHomeView.swift`, `FoodHomeParts.swift` ersetzen; `FoodTimeline.swift` (Logik) bleibt nutzbar; neu `MealCard`, `CaptureField`, `BudgetStrip`, `PortionSlider`, `RhythmBand`.
- Daten: `FoodModels.swift` (`FoodEntry` um optionales `photoFile`), Bilder im App-Container speichern (nicht in SwiftData), Aufräumen beim Löschen.
- Prüfen und ggf. löschen: `FoodLogView.swift`, `FoodHabitViews.swift` (zusammen ca. 1.040 Zeilen, außerhalb eines Kommentars nicht mehr referenziert, Altlast der früheren Entwürfe).
- Coach-Anbindung: Geisterkarten aus `FoodMealPlan.swift`/`FoodPlan.swift`; natürliche Spracheingabe über `FoodVision.swift`/Coach-Aktionskarten.
- Tests: `F7FoodTimelineTests` bleibt; neu Budget- und Portionslogik.

**F. Health · M**
- `HealthView.swift`, `HealthAgeOrb.swift` und `OrbMotion.swift` (in Arbeit bei der laufenden Session; Dateibesitz klären), `BodyAgeView.swift`, `HealthMonitor.swift` (sechs Kapseln in einer Reihe), `HealthAgeLogic.swift` (Faktorenliste nach Wirkung).

**G. Training · M**
- `TrainingView.swift`, `FitnessOverview.swift`, `LiveWorkoutView.swift`, `RoutineEditorView.swift`; Zugang über Today-Karte und Logo-Menü; `app.trainingHomeOpen` und `shownWorkout`-Logik in `RootView` neu prüfen (hing am Plus-Menü); `MuscleMap` als Navigation.

**H. Coach · L (parallele Session beachten)**
- `CoachView.swift` (563 Zeilen) in `CoachSheet`, `ChatStream`, `Composer`, `VoiceModeView` teilen; `CoachProviders.swift` Streaming (SSE) und strukturierte Aktionen (Tool-Aufrufe); `CoachEngine.swift` lokale Antworten bleiben als Rückfall; neu `VoiceSession.swift` (Spracherkennung, Ausgabe); `CoachMemory`, `CoachHistoryViews` in Einstellungen verlinken; Berechtigungen (Mikrofon, Spracherkennung) in `Info.plist` und Zustimmungsdialog erweitern.
- Datenschutz: Zustimmung für externe Dienste gilt auch für Sprache (Text der Erkennung geht an den Anbieter, Audio möglichst nicht).

**I. Einstellungen · M**
- `ProfileView.swift` (616 Zeilen) in `SettingsRoot` plus Unterseiten teilen (`AppearanceSettings`, `DataSourceSettings`, `NotificationSettings`, `CoachSettings`, `FoodSettingsPage`, `SleepTrainingSettings`, `GeneralSettings`, `PrivacySettings`); `ThemeColors.swift`, `AppTheme.swift` (`ThemePicker` zu `ThemeGrid`); Suche über statisches Verzeichnis der Zeilen.
- Gelbe Hinweise nur bei echtem Problem (`sourceSection`, F5-12) beibehalten; Beispieldaten-Schalter bleibt entfernt.

**J. Widgets · S bis M**
- `Shared/WidgetPalette.swift` um Recovery-Satz erweitern; `HealthWidgets/WidgetStyle.swift`, `DayWidgets.swift`, `WeekWidget.swift` lesen die Rollenfarben statt Hex; `ThemeStore.publishPalette` löst Reload aus (besteht).

**K. Qualitätssicherung · fortlaufend**
- `FormaUITests/ScreenTour.swift`: neue Pflichtbilder (Dock ausgeklappt/eingeklappt, Coach-Blatt, Food, Darstellung, Schlafplan), Rundgang prüft Dock-Wechsel.
- Prüfen mit: Dynamic Type bis Accessibility-Größen, VoiceOver, "Bewegung reduzieren", "Transparenz reduzieren", "Kontrast erhöhen", kleines iPhone (SE-Breite) und großes (Pro Max).
- Echter iPhone-Test (nur Maxi): Dock-Morph und Orb-Neigung fühlen sich nur dort richtig an.

**Empfohlene Reihenfolge**
1. **Phase 0** (sofort, unabhängig): B (4b, 4c). Maxi sieht gleich zwei Fehler weg.
2. **Phase 1:** A Fundament. Danach arbeiten alle weiteren Bereiche auf denselben Bausteinen.
3. **Phase 2:** C Dock und Plus-Entfernung, gleichzeitig H Coach-Blatt (beides hängt am Dock).
4. **Phase 3:** I Einstellungen (4a, Farben 4b ganz).
5. **Phase 4:** D Today und F Health (nutzen Kopf-Kollaps).
6. **Phase 5:** E Food (größtes Risiko bei Gefallen; früh Maxi-Zwischenstand zeigen).
7. **Phase 6:** G Training, H Sprachmodus, J Widgets.

---

## 7. Offene Entscheidungen für Maxi und Risiken

1. **Today = Logo.** Stimmt das, oder soll Today ein dritter Reiter bleiben? (Das Konzept braucht dafür nur ein Feld mehr im Dock.)
2. **Food, der Grund.** Drei Fragen genügen: Stört das Grau und Tabellarische? Stört das Erfassen (zu viele Schritte)? Fehlt etwas Bestimmtes (Bilder, Wochenübersicht, Makros)? Antwort vor Phase 5 einholen.
3. **Sprache und Datenschutz.** Erkennung auf dem Gerät und Stimme vom Gerät (privat, schlichter) oder Anbieter-Echtzeit (natürlicher, kostet Geld, Audio verlässt das iPhone)?
4. **Food-Fotos** werden lokal im App-Container gespeichert und nirgends hochgeladen (außer, du schickst ein Foto bewusst an den Coach). Ist das in Ordnung?
5. **Recovery-Farben** dürfen frei gewählt werden. Soll bei "Eigene" die Unterscheidbarkeit erzwungen werden (empfohlen) oder nur gewarnt?
6. **Eigenes Dock** (Plan A) statt nativer Leiste: kostet Aufwand und Barrierefreiheitsarbeit. Plan B ist vorbereitet.

Risiken: (1) Dock und Orb sind nur auf dem iPhone beurteilbar, CI zeigt nur Simulator. (2) Parallele Sessions (Coach, Health Age) ändern dieselben Dateien: Besitz pro Phase festlegen. (3) Nichts davon ist kompiliert; Liquid-Glass-APIs (`GlassEffectContainer`, `glassEffectID`, `tabViewBottomAccessory`) vor dem Bau gegen die iOS-26-Doku prüfen, nicht aus dem Gedächtnis übernehmen. (4) Der Plus-Wegfall ändert Siri- und Steuerelement-Einstiege: Kurzbefehle nach dem Umbau auf dem Gerät prüfen.
