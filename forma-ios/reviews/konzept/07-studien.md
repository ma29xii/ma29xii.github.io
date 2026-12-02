# 07 – Studien- und Formelbasis (Wellness, keine Diagnosen)

Stand: 2026-12-02. Recherche über PubMed-Tool (PMIDs geprüft), Consensus, Web. Zeichen:
- `PMID` ohne Stern = über PubMed-Lookup bestätigt (Journal/Jahr/Band/Seite passen).
- `(*)` = aus Fachwissen zitiert, **nicht** erneut bestätigt. Vor Veröffentlichung in der App prüfen.
- Evidenzlabel in der App: **[Beleg]** = Konsens/mehrere Studien, **[Richtwert]** = Studien, aber Populationsmittel/dünn, **[Heuristik]** = unsere Annahme, nur plausibel.

Alle Zahlenwerte in den Pseudocodes sind Startwerte für Entwickler. Wo sie von uns gesetzt (nicht aus einer Studie) sind, steht `# HEURISTIK`.

---

## 0. Querschnitt: Ehrlich kennzeichnen (gilt für alle Themen)

1. Jede berechnete Zahl bekommt eine Quelle-/Sicherheitsstufe (Beleg / Richtwert / Heuristik) und ein "Warum?" (Tap).
2. Nie "Du bist krank/gestresst/überlastet", sondern "Deine Werte weichen von DEINEM Normalbereich ab. Mögliche Gründe: …".
3. Keine Ursachen-Behauptungen aus Korrelation ("Alkohol hat deine HRV gesenkt" nur als "in deinen Daten: an Tagen mit Alkohol im Schnitt −X %, n=Y").
4. Unsicherheit zeigen: Datenmenge ("basiert auf 9 Nächten"), Konfidenz (niedrig/mittel/hoch), Fehlende Daten statt Scheingenauigkeit. Zahlen runden (Schlaf auf 15 min, Kalorien auf 10/50 kcal).
5. Wearable-Schlafphasen sind Schätzungen. Chinoy et al. 2021, Sleep, PMID 33378539: 7 Consumer-Geräte vs. Polysomnographie; Schlaf/Wach-Erkennung brauchbar, Wach-Erkennung und Phasen deutlich schwächer. -> "Schätzung" labeln, Phasen nie als Grundlage für Warnungen.
6. Regulatorik (kein Rechtsrat): Wellness-Positionierung hängt an der Zweckbestimmung/Wording. Keine Begriffe wie "Diagnose", "erkennt Infektion/COVID/Grippe", "Erkrankungsrisiko", keine Behandlungsempfehlungen. Rechtlich vor Launch prüfen lassen (EU MDR / FDA General-Wellness-Guidance).
7. Standard-Hinweis (kurz, dauerhaft erreichbar): "Forma gibt Wellness-Orientierung, keine medizinische Beratung oder Diagnose. Bei Beschwerden oder anhaltenden Auffälligkeiten ärztlichen Rat einholen."
8. Ausschluss/Vorsicht: unter 18, Schwangerschaft, Essstörungs-Anamnese, bekannte Schlaf-/Herzerkrankung, Medikamente (Betablocker senken Puls/HRV): Hinweis statt Empfehlung.

---

## A) Schlafbedarf (Alter/Individuum)

### 1) Formel / Regel
```
# Tabelle NSF 2015 (h/24h): empfohlen | "kann angemessen sein"
AGE_RANGES = {
  "0-3 Mon":   (14,17) | (11,13)+(18,19),
  "4-11 Mon":  (12,15) | (10,11)+(16,18),
  "1-2 J":     (11,14) | (9,10)+(15,16),
  "3-5 J":     (10,13) | (8,9)+(14,14),
  "6-13 J":    (9,11)  | (7,8)+(12,12),
  "14-17 J":   (8,10)  | (7,7)+(11,11),
  "18-25 J":   (7,9)   | (6,6)+(10,11),
  "26-64 J":   (7,9)   | (6,6)+(10,10),
  ">=65 J":    (7,8)   | (5,6)+(9,9),
}
# AASM/SRS (Paruthi 2016, Kinder, inkl. Naps): 4-12 Mon 12-16 | 1-2 J 11-14 | 3-5 J 10-13 | 6-12 J 9-12 | 13-18 J 8-10
# AASM/SRS (Watson 2015, Erwachsene >=18): >=7 h regelmäßig; <7 h mit Gesundheitsrisiken assoziiert

need_default = Mitte des "empfohlen"-Bereichs      # Erwachsene: 8.0 h
need_user    = clamp(user_override, 6.0, 10.0)      # Erwachsene, manuell einstellbar
# Optionale Individualisierung (nur wenn >=14 Nächte Daten UND kein Dauerdefizit):
#   Freie Tage ohne Wecker, Median der Schlafdauer -> Hinweis "dein Bedarf liegt vermutlich bei ca. X h"
#   Nur anzeigen, wenn Median(Freitage, >=5) innerhalb [need_default-1.5, need_default+1.5]
time_in_bed = need / sleep_efficiency               # Effizienz = Median der letzten 14 Nächte, clamp 0.80..0.95, Default 0.90
bedtime     = wake_time - time_in_bed
```
Schlafbedarf immer als **Bereich** zeigen (z. B. "7–9 h, dein Ziel 8 h"), nie als scharfe Zahl.

### 2) Quellen
- Hirshkowitz M. et al., 2015, Sleep Health 1(1):40–43. National Sleep Foundation's sleep time duration recommendations. PMID 29073412, doi 10.1016/j.sleh.2014.12.010 (*DOI aus Gedächtnis).
- Watson N.F. et al., 2015, Sleep 38(6):843–844 (AASM/SRS Consensus Statement, Erwachsene ≥7 h). PMID 26039963.
- Paruthi S. et al., 2016, J Clin Sleep Med 12(6):785–786 (AASM Konsens Kinder/Jugendliche). PMID 27250809.
- Kitamura S. et al., 2016, Sci Rep 6:35812 (individueller optimaler Schlaf, potenzielle Schlafschuld). PMID 27775095, doi 10.1038/srep35812.

### 3) Evidenz und Grenzen
- Stark für die Bereiche als Populationsmittel: Expertenpanel mit systematischer Literaturanalyse (RAND/UCLA-Verfahren) bzw. AASM/SRS-Konsens.
- Schwach für Individuen: Bedarf variiert (Genetik, Alter, Training, Krankheit). Kitamura 2016 (Labor, n klein, nur Männer): optimale Schlafdauer variiert zwischen Personen. Die Grenzen "kann angemessen sein" sind weicher als "empfohlen".
- Beziehung Schlafdauer–Mortalität ist U-förmig, aber rein beobachtend (Reverse Causation: Krankheit -> langer Schlaf).
- Wearable-Schlafdauer hat Messfehler (siehe 0.5).

### 4) Kennzeichnung in der App
"Richtwert für dein Alter laut National Sleep Foundation / AASM. Dein persönlicher Bedarf kann abweichen." Individuelle Schätzung als "Schätzung aus deinen Daten (Heuristik)", nie als "dein genetischer Bedarf".

---

## B) Schlafschuld (Sleep Debt)

### 1) Formel / Regel
```
N = need_user                         # h
for each night k = 0..13 (0 = letzte Nacht):
    tst_k   = Nacht-TST + nap_credit_k          # nap_credit: siehe K
    diff_k  = N - tst_k
    signed_k = diff_k            if diff_k > 0        # Defizit voll
               0.5 * diff_k      if diff_k <= 0       # Überschuss nur halb anrechnen, # HEURISTIK
    w_k = 0.5 ** (k / 7)                        # Halbwertszeit 7 Tage, # HEURISTIK
debt = clamp( sum_k(w_k * signed_k), 0, 10 )    # Obergrenze 10 h gegen Scheingenauigkeit
Anzeige: <1 h "kaum"; 1-3 h "leicht"; 3-6 h "mittel"; >6 h "hoch"     # Stufen HEURISTIK
# Erholungsregel (Vorschlag, nicht Berechnung):
recommended_extra = min(1.0 h/Nacht, debt / 4)          # max. +1 h pro Nacht, 
# Aufwachzeit nicht um mehr als ~1 h verschieben (Regelmäßigkeit, Sletten 2023)
# Nie "Schlafschuld in einer Nacht abbauen" empfehlen.
```
Begründung der Form: Defizite sammeln sich schnell an, Erholung läuft langsamer und ist unvollständig.

Belegte Eckdaten für die Begründung:
- Van Dongen 2003: 14 Tage mit 6 h Bettzeit -> kognitive Defizite wie ca. 1 Nacht Totalentzug, 4 h -> ca. 2 Nächte. Wichtig: subjektive Müdigkeit nahm weniger zu als die Leistungsdefizite (Betroffene unterschätzen ihr Defizit).
- Belenky 2003: 7 Nächte mit 3, 5, 7 oder 9 h Bettzeit; 3-h- und 5-h-Gruppe erreichten nach 3 Erholungsnächten (8 h) die Ausgangsleistung nicht wieder.
- Pejovic 2013 (Am J Physiol Endocrinol Metab; PMID nicht bestätigt): nach 6 Nächten à 6 h und 3 Nächten à 10 h normalisierten sich Schläfrigkeit und IL-6, Vigilanzleistung (PVT) nicht.
- Kitamura 2016: 1 h potenzielle Schlafschuld braucht ca. 4 Tage verlängerten Schlaf (Labor), also nicht 1:1 pro Nacht.
- Depner 2019 (Curr Biol 29:957, PMID 30827911): Wochenend-Erholungsschlaf verhinderte metabolische Verschlechterung nicht (Labor, klein).
- Sletten 2023 NSF Konsens (Sleep Health, PMID 37684151): regelmäßige Zeiten wichtig, Aufholschlaf am freien Tag kann bei Defizit nützlich sein.

### 2) Quellen
- Van Dongen H.P.A. et al., 2003, Sleep 26(2):117–126. PMID 12683469.
- Belenky G. et al., 2003, J Sleep Res 12(1):1–12. PMID 12603781.
- Banks S. et al., 2010, Sleep 33(8):1013–1026 (Dosis-Wirkung einer Erholungsnacht). PMID 20815182.
- Kitamura S. et al., 2016, Sci Rep 6:35812. PMID 27775095.
- Sletten T.L. et al., 2023, Sleep Health, NSF-Konsens Schlafregelmäßigkeit. PMID 37684151.
- Rupp T.L. et al., 2009, Sleep 32(3):311–321 (Sleep banking: Vorschlaf schützt teils). PMID 19294951.

### 3) Evidenz und Grenzen
- Mittel für "Defizit wirkt kumulativ, Erholung braucht mehrere Nächte": mehrere kontrollierte Laborstudien. Aber: kleine Stichproben, junge Gesunde, enge Settings.
- Es gibt **keine** validierte Formel für "Schlafschuld in Stunden". Unser Modell (Halbwertszeit 7 d, Überschuss ×0,5) ist eine **Heuristik**. Kitamura's Schätzung braucht Laborprotokoll (mehrere Nächte Extended Sleep), in einer App nicht reproduzierbar.
- Individuelle Vulnerabilität unterschiedlich (Van Dongen 2004, Sleep 27:423, PMID 15164894, trait-ähnliche Unterschiede).
- Tracker-Fehler addieren sich über 14 Nächte zu Schlafdauer-Bias.

### 4) Kennzeichnung in der App
"Geschätzte Schlafschuld (Heuristik): Differenz zwischen deinem Ziel und deinem tatsächlichen Schlaf der letzten 14 Nächte, neuere Nächte zählen mehr." Unter jeder Zahl: "Erholung braucht meist mehrere Nächte, nicht eine lange." Kein Medizin-Claim ("Schlafschuld erhöht dein Risiko für …"). Bei fehlenden Nächten (<10 von 14) Anzeige ausgrauen.

---

## C) Schlafplan, Zyklen, Chronotyp

### 1) Formel / Regel
**90-Minuten-Zyklen nur als Komfortfunktion, nicht als Wissenschaft verkaufen.**
```
cycle_len = clamp(median_cycle_user, 80, 110)  # Default 95 min (Median Cajochen 2023: 96 min); aus Wearable nur wenn >=14 Nächte, sonst Default
latency   = clamp(median_latency_user, 5, 30)  # Default 15 min
wake      = Ziel-Aufstehzeit
for n in (4,5,6):                              # Zyklen
    bed_n = wake - latency - n * cycle_len
# Anzeige als Fenster (+/- 15 min), NICHT als "genau dann zum Zyklusende aufstehen"
# Priorität bleibt: need (A) erreichen und Zeiten regelmäßig halten (+/- 30 min)
```
**Chronotyp nach MCTQ (Roenneberg):**
```
# Eingaben: Schlafbeginn SO_w/SO_f, Schlafende SE_w/SE_f, an Arbeits- (w) / freien (f) Tagen
SD = SE - SO (in h, über Mitternacht korrigieren)
MSW = SO_w + SD_w / 2
MSF = SO_f + SD_f / 2
SD_week = (5*SD_w + 2*SD_f) / 7             # bei 5 Arbeitstagen
MSF_sc = MSF - 0.5 * (SD_f - SD_week)  if SD_f > SD_week else MSF     # Korrektur für Schlafschuld-Überhang
social_jetlag = abs(MSF - MSW)               # in h
# Gültig nur: freie Tage OHNE Wecker; >=2 freie Nächte in Daten, bevorzugt Median über 4 Wochen
# Chronotyp = MSF_sc relativ zur eigenen Altersgruppe/Population (spät: > ca. 5:00-5:30 Uhr, früh: < ca. 3:30-4:00; Mittel in Europa ca. 4:30-5:00) # Richtwert, nicht fest
# Zusätzlich optional: Regularitäts-Index SRI = 100 * (2*P(gleicher Zustand zu t und t+24h) - 1)  (Phillips 2017 (*))
```
Chronotyp verschiebt sich mit Alter (Jugend spät, im Alter früher) und Lichtexposition. Zeitpunkte als Vorschlag: Licht morgens, Koffein-/Alkoholzeit (siehe I/J), kein Zwang zum Umbau.

### 2) Quellen
- Roenneberg T., Wirz-Justice A., Merrow M., 2003, J Biol Rhythms 18(1):80–90 (MCTQ). PMID 12568247.
- Roenneberg T. et al., 2007, Curr Biol 17(11):R44–45 (Social jetlag). PMID 17240323.
- Roenneberg T., Pilz L.K., Zerbini G., Winnebeck E.C., 2019, Biology (Basel) 8(3):54 (Chronotype and social jetlag: a (self-)critical review). PMID 31336976.
- Cajochen C. et al., 2023/24, Sleep Health, "Ultradian sleep cycles: frequency, duration, and associations with individual and environmental factors" (369 Personen, 6064 Zyklen, Median 96 min, große Streuung, 1. Zyklus kürzer, PMID nicht bestätigt).
- Sletten T.L. et al., 2023, Sleep Health, NSF Konsens Regelmäßigkeit. PMID 37684151.

### 3) Evidenz und Grenzen
- Zyklen: reale NREM/REM-Zyklen dauern im Mittel ca. 90–100 min, aber mit großer Streuung zwischen Personen und Nächten (Cajochen 2023: Median 96 min, nicht normalverteilt, erster Zyklus kürzer, verändert durch Schlafdruck, Alter, Geschlecht). Die Behauptung, man müsse "am Ende eines 90-min-Zyklus" aufwachen, um erholter zu sein, ist wissenschaftlich dünn belegt. Schlafträgheit hängt eher davon ab, aus welcher Tiefschlafphase man geweckt wird (Zeit seit Einschlafen, Schlafdruck) und der Wach-/Erkennungsgenauigkeit des Wearables.
- Gesamtdauer + Regelmäßigkeit haben deutlich bessere Evidenz als Zyklus-Timing.
- MCTQ: validiertes Selbstbericht-Instrument (Korrelation mit Aktigraphie/Melatonin moderat). Fragebogen-Fehler: Wecker an freien Tagen, Schichtarbeit, Schlafmedikation, Kinder. Roenneberg 2019 diskutiert Grenzen von MSFsc selbst.
- Social Jetlag mit Übergewicht, Rauchen, Befindlichkeit assoziiert (querschnittlich, Kausalität offen).

### 4) Kennzeichnung in der App
"Zyklus-Tipp (Richtwert): Ein Schlafzyklus dauert bei dir ca. 95 min, individuell 70–120 min. Wichtiger als Zyklus-Treffer sind genug Schlaf und feste Zeiten." Chronotyp als "Selbstauskunft + Daten, Orientierung". Smart-Alarm (Wecken im Leichtschlaf): nur "kann sanfter sein, Wirkung nicht sicher belegt".

---

## D) Krankheitsfrüherkennung mit Wearables ("Auffälligkeits-Hinweis")

### 1) Formel / Regel
Ziel: **Abweichung vom eigenen Normalbereich** melden, keine Krankheit benennen.
```
METRICS = {
  rhr:   {src:"Schlaf-Ruhepuls (niedrigster 5-min-Mittel oder Schlafmittel)", dir:+1, floor_sigma:2.0 bpm},
  hrv:   {src:"ln(RMSSD) nächtlicher Mittelwert",                            dir:-1, floor_sigma:0.10},
  resp:  {src:"Atemfrequenz im Schlaf",                                      dir:+1, floor_sigma:0.5 /min},
  temp:  {src:"Handgelenk-Hauttemperatur-Abweichung im Schlaf (relativ!)",   dir:+1, floor_sigma:0.15 °C},
}
baseline_window = letzte 28 Tage, ohne die letzten 1-2 Nächte, ohne markierte Tage (Alkohol, Krank, Reise, Zyklus-Lutealphase wenn bekannt)
Voraussetzung: >=14 gültige Nächte, Tragezeit im Schlaf >=4 h, sonst keine Bewertung ("zu wenig Daten")

for m in METRICS:
    med   = median(x_baseline)
    mad   = median(|x_baseline - med|)
    sigma = max(1.4826 * mad, floor_sigma)                 # robuste SD (Leys 2013), Boden gegen Überempfindlichkeit
    z_m   = dir_m * (x_today - med) / sigma                # positiv = "in kritische Richtung"
    z_m   = clip(z_m, -5, 5)

# Tages-Index
S_t = mean(z_m für verfügbare Metriken)                    # mind. 2 Metriken verfügbar
n_hi = Anzahl m mit z_m >= 2

# Stufen (alle HEURISTIK, an Daten kalibrieren):
Stufe 1 "leicht abweichend":   n_hi >= 2   ODER  S_t >= 1.5
Stufe 2 "deutlich abweichend": (n_hi >= 2 UND 2. Nacht in Folge)  ODER  S_t >= 2.5  ODER CUSUM-Alarm
# CUSUM (einseitig, auf S_t):
C_t = max(0, C_{t-1} + S_t - k)     k = 0.5
Alarm wenn C_t > h                  h = 4 (ARL0 ~ 168 Tage bei idealen Gaußdaten) bis 5 (ARL0 ~ 465)
Nach Alarm: C zurücksetzen auf 0 nach 3 normalen Nächten; Mindestabstand 7 Tage zwischen Hinweisen
# Confounder-Gate (unterdrücken oder umetikettieren):
alkohol_gestern, spätes/schweres Training <12 h vor Schlaf, Zeitzonen-/Höhenwechsel, Hitze, Zyklus (Temp +0.2..0.5 °C Lutealphase), neue Medikamente, <5 h Schlaf
-> Hinweistext nennt wahrscheinlichen Confounder statt Stufe 2
```
Wichtig: Positiver Vorhersagewert klein. Rechenbeispiel (illustrativ, nicht aus Studie): Tagesprävalenz einer relevanten Erkrankung 3 %, Sensitivität 70 %, Spezifität 95 % -> PPV ≈ 30 %. Heißt: ~2 von 3 Hinweisen sind Fehlalarme. Daher Mindestabstand, Zwei-Nächte-Regel, sanfte Texte.

Textbausteine:
- Stufe 1: "Ruhepuls und HRV liegen heute etwas außerhalb deines Normalbereichs. Das passiert oft nach Alkohol, Stress, spätem Training oder wenig Schlaf."
- Stufe 2: "Seit 2 Nächten weichen mehrere Werte von deinem Normalbereich ab (Ruhepuls +6 bpm, HRV −25 %). Gönn dir heute Ruhe. Das ist keine Diagnose. Bei Symptomen oder Sorgen frag einen Arzt."

### 2) Quellen
- Mishra T. et al., 2020, Nat Biomed Eng 4(12):1208–1220 (Pre-symptomatic detection of COVID-19 from smartwatch data). PMID 33208926, doi 10.1038/s41551-020-00640-6.
- Radin J.M. et al., 2020, Lancet Digit Health 2(2):e85–e93 (Fitbit-RHR/Schlaf für Grippe-Surveillance auf Bundesstaaten-Ebene). PMID 33334565, doi 10.1016/S2589-7500(19)30222-5.
- Smarr B.L. et al., 2020, Sci Rep 10:21640 (Feasibility of continuous fever monitoring using wearable devices; TemPredict, Oura). PMID 33318528, doi 10.1038/s41598-020-78355-6. Hinweis: die Sci-Rep-Nummer 10:14804 gehört NICHT zu diesem Paper.
- Quer G. et al., 2021, Nat Med 27(1):73–77 (Wearable sensor data and self-reported symptoms for COVID-19 detection). PMID 33122860, doi 10.1038/s41591-020-1123-x.
- Alavi A. et al., 2022, Nat Med 28:175–184 (Echtzeit-Alarmsystem mit CuSum-ähnlichem Ansatz auf RHR/Schritten). PMID 34845389. Zahlen nicht geprüft, nur als Methodenvorbild.
- Leys C. et al., 2013, J Exp Soc Psychol 49:764–766 (MAD statt SD für Ausreißer), doi 10.1016/j.jesp.2013.03.013 (*).
- Page E.S., 1954, Biometrika 41:100–115 (CUSUM) (*). ARL-Werte nach Hawkins & Olwell, Cumulative Sum Charts, 1998 (*).

### 3) Evidenz und Grenzen
- Mishra 2020: 32 COVID-Fälle aus ca. 5.300 Teilnehmern; 26 (81 %) hatten Auffälligkeiten in Puls, Schritten oder Schlaf; 22 von 25 (mit Symptomangabe) am/vor Symptombeginn erkannt, 4 mindestens 9 Tage früher; mit zweistufigem Ruhepuls-Alarm hätten retrospektiv 63 % vor Symptombeginn erkannt werden können. **Nur Infizierte analysiert, Spezifität/Fehlalarme nicht berichtet**; retrospektiv, kleine n, Selbstselektion (Fitbit-Besitzer).
- Radin 2020: Populationsebene (47.249 Fitbit-Nutzer, 5 US-Staaten); erhöhter Ruhepuls + mehr Schlaf verbessert Vorhersage der CDC-Grippe-Rate (r bis 0,84–0,97). **Nicht** Individuum-Diagnostik.
- Smarr 2020: erste 50 selbstberichtete COVID-Fälle (TemPredict); Hauttemperatur-Anstiege sichtbar und mit gemeldetem Fieber korreliert; Machbarkeitsstudie.
- Quer 2021: 30.529 Teilnehmer, 54 positiv / 279 negativ unter Symptomatischen; AUC 0,80 (Sensor+Symptome) vs. 0,71 (nur Symptome) -> mäßig, nicht diagnostisch.
- Alle Studien COVID/Influenza, Zeit 2016–2020, teils ungeimpft/frühe Varianten; Übertragbarkeit auf "allgemeine Infekte" plausibel, aber schwach belegt. Keine RCTs mit klinischem Nutzen.
- Hauttemperatur am Handgelenk: nur relative Abweichung im Schlaf sinnvoll (Umgebung, Tragesitz). Atemfrequenz: nachts aus PPG geschätzt, geringe Streuung, hilfreich.
- Statistik-Grenzen: Autokorrelation und Nicht-Normalität machen reale Fehlalarmrate höher als ARL-Tabellen. Baselines driften (Fitness, Jahreszeit).

### 4) Kennzeichnung in der App
Bezeichnung "Auffälligkeits-Hinweis" / "Erholung gestört", nie "Infekt-Warnung". Immer anzeigen: welche Werte (mit Zahl), Vergleich zum eigenen Normalbereich, Konfidenz (Datenlage), mögliche harmlose Gründe, "keine Diagnose". Nutzer kann Hinweise abschalten und Tage als "Alkohol/Reise/krank" markieren (Baseline-Ausschluss).

---

## E) Belastungssteuerung (ACWR, Banister, TRIMP)

### 1) Formel / Regel
```
# 1) Tageslast L_t (eine Einheit, siehe unten)
# sRPE (Foster 2001): L = RPE(CR10, 0-10) * Dauer_min
# HR-TRIMP (Banister 1991 (*)): dHR = (HR_ex - HR_rest)/(HR_max - HR_rest)
#   TRIMP = Dauer_min * dHR * 0.64 * exp(1.92*dHR)   (Männer)
#           Dauer_min * dHR * 0.86 * exp(1.67*dHR)   (Frauen)
#   Alternativ Edwards (1993) (*): Zonen 50-60/60-70/70-80/80-90/90-100 % HRmax -> Gewicht 1..5, Summe Minuten*Gewicht
# Pro Nutzer EINE Einheit festlegen; nicht mischen. Fehlende sRPE -> HR-TRIMP, Krafttraining -> sRPE.

# 2) EWMA-ACWR (Williams 2017) statt Rolling Average
lam_a = 2/(7+1)  = 0.25
lam_c = 2/(28+1) = 0.069
A_t = lam_a * L_t + (1-lam_a) * A_{t-1}       # akute Last
C_t = lam_c * L_t + (1-lam_c) * C_{t-1}       # chronische Last
ACWR = A_t / C_t
Initialisierung: A_0 = C_0 = Mittel der ersten 7 Tage; Anzeige erst ab >=28 Tagen Historie
Trainingspausen: L_t = 0 für Ruhetage (nicht überspringen!)
Schutz: wenn C_t < Boden (z. B. < 20 % des eigenen 90-Tage-Medians) -> ACWR ausblenden (Nenner instabil)  # HEURISTIK
# Zonen nach Gabbett 2016 (Teamsport!); in App weich benennen:
ACWR < 0.8:   "niedrig (ggf. Detraining)"
0.8..1.3:     "im Rahmen"
1.3..1.5:     "erhöht"
> 1.5:        "stark erhöht"
# Keine Verletzungswahrscheinlichkeit angeben.
# Optional: "uncoupled" ACWR (Chronik OHNE aktuelle Woche), vermeidet gekoppelte Korrelation (Lolli 2019)

# 3) Banister Impulse-Response (Fitness-Fatigue), nur Orientierung
Fitness_t = sum_{s<t} w_s * exp(-(t-s)/tau1)    tau1 = 42 d   (Praxis-PMC "CTL"; Literatur ~30-60 d)
Fatigue_t = sum_{s<t} w_s * exp(-(t-s)/tau2)    tau2 = 7 d    (Praxis-PMC "ATL"; Literatur ~5-15 d)
Form_t    = Fitness_t - Fatigue_t               ("Frische", TSB)
# Parameter NICHT pro Person fitten (instabil), feste Konstanten.
```
Wochenanstieg: Die "10-%-Regel" ist eine Faustregel ohne belastbare Studienbasis (*). Nicht als Fakt verkaufen.

### 2) Quellen
- Gabbett T.J., 2016, Br J Sports Med 50(5):273–280 (The training-injury prevention paradox). PMID 26758673.
- Impellizzeri F.M. et al., 2020, Int J Sports Physiol Perform 15(6):907–913 (Acute:Chronic Workload Ratio: conceptual issues and fundamental pitfalls). PMID 32502973.
- Williams S. et al., 2017, Br J Sports Med 51(3):209–210 (Better way to determine ACWR? EWMA). PMID 27650255.
- Murray N.B. et al., 2017, Br J Sports Med 51(9):749–754 (EWMA vs. Rolling Average). PMID 28003238.
- Lolli L. et al., 2019, Br J Sports Med 53(15):921–922 (Mathematical coupling im ACWR). PMID 29101104.
- Gabbett T.J., 2020, Br J Sports Med 54(1):58–66 (Debunking the myths about training load). PMID 30366966.
- Hulin B.T. et al., 2016, Br J Sports Med 50(4):231–236 (hohe chronische Last kann Verletzungsrisiko senken). PMID 26511006.
- Morton R.H., Fitz-Clarke J.R., Banister E.W., 1990, J Appl Physiol 69(3):1171–1177 (Modeling human performance in running). PMID 2246166.
- Busso T., 2003, Med Sci Sports Exerc 35(7):1188–1195 (Variable dose-response). PMID 12840641.
- Foster C. et al., 2001, J Strength Cond Res 15(1):109–115 (sRPE). PMID 11708692.
- Calvert T.W. et al., 1976, IEEE Trans Syst Man Cybern SMC-6:94–102 (*). Banister E.W. et al., 1975, Aust J Sports Med 7:57–61 (*).

### 3) Evidenz und Grenzen
- ACWR: Stark umstritten. Gabbett 2016 (Sweet Spot 0,8–1,3; ≥1,5 hohes Risiko) basiert auf Teamsport-Profis, Beobachtungsdaten. Impellizzeri 2020: keine theoretische Grundlage, gekoppelte Quotienten erzeugen Scheinkorrelation (Lolli 2019), willkürliche Schwellen, Ignorieren der absoluten Last, schwache Vorhersage. Gabbett 2020 verteidigt das Konzept. EWMA (Williams/Murray 2017) sensitiver gegenüber Lastverteilung, Verletzungsvorhersage dennoch begrenzt.
- Banister-Modell: Gute Beschreibung von Gruppendaten, Parameterfit pro Person schlecht konditioniert, braucht viele Leistungstests; fürs Wellness-"Frische"-Gefühl als grobe Dynamik brauchbar, nicht als Leistungsprognose.
- TRIMP/sRPE: sRPE valide gegen HR-Methoden bei vielen Sportarten; HR am Handgelenk (Optik) bei Intervallen ungenau; HRmax-Schätzfehler.
- Alle Quellen: Leistungs-/Teamsportler, überwiegend Männer; Freizeitsportler kaum untersucht.

### 4) Kennzeichnung in der App
Nicht "Verletzungsrisiko", sondern "Belastungstrend: Letzte 7 Tage im Verhältnis zu deinen letzten 4 Wochen". Label: "Richtwert aus dem Teamsport, individuell verschieden, keine Verletzungsprognose". "Form/Frische" = "Modell-Schätzung (Banister), nur Orientierung". Bei <28 Tagen Daten: "Noch zu wenig Daten".

---

## F) HRV-geführtes Training

### 1) Formel / Regel
```
# Messung: ln(RMSSD) täglich, möglichst standardisiert (morgens liegend 1-5 min ODER nächtlicher Schlafmittelwert; nicht mischen)
x_t   = ln(RMSSD_t)
r7    = mean(x über 7 Tage, mind. 4 gültige Werte)
b60   = mean(x über 60 Tage, mind. 30 gültige Werte)
sd60  = std(x über 60 Tage)
lower = b60 - 0.75 * sd60 ;  upper = b60 + 0.75 * sd60         # "Normalbereich" (Plews/Buchheit; Alternative 0.5*SD = SWC)
cv7   = std(x_7d) / mean(x_7d) * 100

Ampel:
  grün  : lower <= r7 <= upper          -> geplantes Training ok
  gelb  : r7 < lower  (1 Woche) oder einzelner Tag < b60 - 1.5*sd60 -> Intensität/Volumen reduzieren oder leichter Tag
  orange: r7 < lower > 7 Tage in Folge UND Ruhepuls erhöht UND Schlaf/Stimmung schlecht -> Erholungswoche erwägen
  r7 > upper UND cv7 sehr niedrig, Leistung/Stimmung schlecht -> "Sättigung" möglich: nicht zusätzlich pushen # uneinheitlich, nur Hinweis
Einzeltage nie als Grund für Absage nutzen; Trend (7 Tage) zählt.
Datenvoraussetzung: >=3 gültige Messungen/Woche; <30 Messungen in 60 Tagen -> "Baseline wird noch aufgebaut"
```
HealthKit-Hinweis (Praxis, keine Studie): Apple liefert `heartRateVariabilitySDNN` (nicht RMSSD) mit unregelmäßigen Messzeitpunkten; RMSSD nur aus Beat-to-Beat-Daten (`HKHeartbeatSeries`). Nicht mit RMSSD-Quellen (Garmin, Oura, Polar) mischen: eine Metrik pro Nutzer. Betablocker, Alkohol, Infekt, Koffein, Atemmuster verändern Werte.

### 2) Quellen
- Plews D.J. et al., 2013, Sports Med 43(9):773–781 (Training adaptation and HRV in elite endurance athletes: opening the door to effective monitoring). PMID 23852425.
- Buchheit M., 2014, Front Physiol 5:73 (Monitoring training status with HR measures: do all roads lead to Rome?). PMID 24578692.
- Plews D.J. et al., 2014, Int J Sports Physiol Perform 9(6):1026–1032 (Comparison of HRV recording with smartphone photoplethysmography etc.). PMID 24700160 (Titel nicht geprüft; Zuordnung nur über Zitat-Lookup).
- Kiviniemi A.M. et al., 2007, Eur J Appl Physiol 101(6):743–751 (Endurance training guided individually by daily HRV measurements). PMID 17849143.
- Vesterinen V. et al., 2016, Med Sci Sports Exerc 48(7):1347–1354 (Individual endurance training prescription with HRV). PMID 26909534.
- Manresa-Rocamora A. et al., 2021, Int J Environ Res Public Health 18(19):10299 (HRV-guided training: Methodological systematic review with meta-analysis). PMID 34639599. Effektgrößen nicht erneut geprüft.

### 3) Evidenz und Grenzen
- Querschnitt/Beobachtung: HRV-Trends gehen mit Trainingsbelastung und Erholung zusammen (Plews 2013, Buchheit 2014, überwiegend Elite-Ausdauer).
- Interventionsstudien (Kiviniemi 2007, Vesterinen 2016 u. a.): Vorteile für HRV-geführtes gegenüber starr geplantem Training teils vorhanden, klein bis moderat, kleine n, hohe Heterogenität; Meta-Analyse (Manresa-Rocamora 2021) vorsichtig lesen.
- Schwellen (0,75 SD, 7/60 Tage) sind Konvention aus Praxis/Forschungsgruppen, nicht bis in jedes Detail validiert. Interpretation hoher HRV bei Übermüdung ("parasympathische Sättigung") uneinheitlich.
- Messrauschen: tägliche Variation groß, daher 7-Tage-Mittel.
- Evidenz hauptsächlich für Ausdauer; für Kraft/Gemischtes dünn.

### 4) Kennzeichnung in der App
"Dein HRV-Trend (7-Tage-Schnitt) im Vergleich zu deinem Normalbereich der letzten 60 Tage." "Empfehlung, kein Befehl: Wenn du dich gut fühlst, zählt das auch." Subjektives Befinden (1–5 Frage) immer mit anzeigen/abfragen. Quelle der HRV (SDNN/RMSSD, Gerät) nennen.

---

## G) Resilienz/Stress aus HRV

### 1) Formel / Regel
Keine "Resilienz" oder "Stress-Diagnose", sondern **Erholungs-/Belastungsindikator**.
```
# Nächtlicher Erholungsindex (Tageszahl 0-100)
zH = robust_z( ln(RMSSD_night),  Basis 28-60 d)           # höher = besser
zR = robust_z( RHR_sleep,         Basis 28-60 d)          # niedriger = besser
zB = robust_z( resp_sleep,        Basis 28-60 d)          # niedriger/stabil = besser
rec_raw = 0.5*zH - 0.35*zR - 0.15*zB                      # Gewichte HEURISTIK
rec_idx = clamp(50 + 15 * rec_raw, 0, 100)                # 50 = dein Normal

# Tagsüber "Anspannung" (optional, nur in ruhigen Fenstern):
  Fenster: 5 min, Bewegung gering (Schritte/min < 5), kein Training +-2 h, Position sitzend
  stress_idx = -robust_z( ln(RMSSD_5min), Basis = Median der ruhigen Tagesfenster 28 d )
  Anzeige nur Tendenz (niedrig/mittel/hoch), nicht Prozent.
  LF/HF NICHT als "Sympathikus-Balance" verwenden.

# "Erholungsfähigkeit" (Resilienz-Ersatz)
event = Tag mit rec_idx < 35 (z. B. nach Krank/Alkohol/Stress)
recovery_days = Tage bis rec_idx wieder >= 45 (Median der letzten 90 d, >=3 Events nötig)
Anzeige: "Dein Körper findet nach Belastung meist in ~2 Tagen zurück zu deinem Normal." # nur Beschreibung, kein Gesundheitsurteil
```

### 2) Quellen
- Kim H.-G. et al., 2018, Psychiatry Investig 15(3):235–245 (Stress and Heart Rate Variability: A Meta-Analysis and Review of the Literature). PMID 29486547.
- Laborde S., Mosley E., Thayer J.F., 2017, Front Psychol 8:213 (HRV and cardiac vagal tone in psychophysiological research: recommendations). PMID 28265249.
- Shaffer F., Ginsberg J.P., 2017, Front Public Health 5:258 (An overview of HRV metrics and norms). PMID 29034226.
- Task Force of the ESC and NASPE, 1996, Circulation 93(5):1043–1065 (HRV standards). PMID 8598068.
- Billman G.E., 2013, Front Physiol 4:26 (LF/HF ratio misleading) (*).

### 3) Evidenz und Grenzen
- Gruppenebene: Stress und niedrigere vagale HRV-Parameter (RMSSD/HF) sind assoziiert (Kim 2018, Meta-Analyse, heterogen).
- Individuell: HRV ist unspezifisch (Atmung, Fitness, Alter, Koffein, Infekt, Schlaf, Medikamente). Schwache Evidenz, dass Wearable-HRV psychische Resilienz oder "Stresslevel" einzelner Personen valide misst.
- "Resilienz-Scores" einzelner Hersteller sind Eigenentwicklungen ohne öffentliche Validierung (nicht geprüft, ich habe keine Validierungsstudie gefunden).
- LF/HF als Sympathikus-/Parasympathikus-Balance gilt als irreführend.

### 4) Kennzeichnung in der App
Name: "Erholung" / "Anspannung (Schätzung)", nicht "Stress-Diagnose" oder "Resilienz". Text: "Basiert auf Herzfrequenz-Variabilität. Sie hängt auch von Schlaf, Alkohol, Training, Atmung und Gerät ab. Das ist keine Messung deiner Psyche." Hinweis bei dauerhaft niedrigen Werten + Beschwerden: ärztlichen Rat suchen.

---

## H) Adaptive Kalorien / TDEE

### 1) Formel / Regel
```
# 1) Gewichtstrend (exponentiell geglättet, "Hacker's Diet"-Prinzip, Walker 1991 (*))
alpha = 0.10                                   # 0.05 (träge) .. 0.15 (reaktiv), # HEURISTIK
T_t   = T_{t-1} + alpha_eff * (W_t - T_{t-1})
alpha_eff bei Lücken von g Tagen: 1 - (1-alpha)^g   (oder einfach T unverändert halten)
Ausreißer: wenn |W_t - T_{t-1}| > max(2.0 kg, 4*MAD_14d) -> markieren, mit halbem Gewicht eingehen lassen  # HEURISTIK
Init: T_0 = Median der ersten 3 Wägungen

# 2) Beobachtete Energiebilanz im Fenster n (14-28 Tage)
dT_kg  = T_end - T_start                       # aus TREND, nie aus Rohwerten
I_mean = mean(geloggte kcal der Tage mit Log vollständig)
rho    = 7700 kcal/kg                          # Startwert, siehe Kritik; Spanne 5500..7700 (Fett ~9400, fettfrei ~1800 kcal/kg, Hall 2008 (*))
TDEE_obs = I_mean - rho * dT_kg / n

# 3) Prior + Glättung (Kalman-/EMA-artig)
BMR   = Mifflin-St Jeor (1990 (*)): 10*kg + 6.25*cm - 5*alter + s    (s=+5 Männer, -161 Frauen)
TDEE_prior = BMR * PAL  (PAL 1.35..1.75 je Selbsteinschätzung)
w_data = min(1, n_valid_days/21) * min(1, logged_ratio/0.8)
TDEE_new = TDEE_prev + beta * w_data * (TDEE_obs - TDEE_prev) ;   beta = 0.15 (täglich neu berechnen), # HEURISTIK
TDEE_new = clamp(TDEE_new, 0.95*BMR, 2.6*BMR)
Mindestdaten: >=14 Tage, >=10 Wägungen, >=80 % geloggte Tage, sonst Prior anzeigen ("noch ungenau")
Ziel: kcal_target = TDEE_new + deficit/surplus ; Defizit ≤ ~0.5-1 % KG/Woche, Untergrenze max(BMR, 1500 M / 1200 F) # Konvention, kein Studienwert

# Erwartung zeigen (dynamisch statt 3500-Regel):
Gewicht_nach_Wochen: Halbwertszeit der Anpassung ~ Monate bis ~1 Jahr (Hall 2011); Kurzfristig grob 1 kg pro 7700 kcal Defizit als Startnäherung, verlangsamt sich
Zusatz: jeder 1 kg weniger senkt TDEE größenordnungsmäßig um ca. 20-25 kcal/Tag (Modellannahme Hall) -> TDEE nach Gewichtsabnahme neu schätzen lassen, nicht fix lassen
```
Praxis: Wasser/Glykogen/Darminhalt/Zyklus/Salz verschieben Wägungen um ±0,5–1,5 kg, daher Trend und ≥14 Tage. Erste 1–2 Diätwochen überschätzen Fettverlust (Glykogen).

### 2) Quellen
- Hall K.D. et al., 2011, Lancet 378(9793):826–837 (Quantification of the effect of energy imbalance on bodyweight; dynamisches Modell, Halbwertszeit ~1 Jahr). PMID 21872751, doi 10.1016/S0140-6736(11)60812-X.
- Thomas D.M. et al., 2013, Int J Obes 37(12):1611–1613 (Can a weight loss of one pound a week be achieved with a 3500-kcal deficit? Commentary on a commonly accepted rule; Regel überschätzt Gewichtsverlust in 7 Experimenten). PMID 23628852, doi 10.1038/ijo.2013.51.
- Hall K.D., 2008, Int J Obes 32:573–576 (What is the required energy deficit per unit weight loss?) (*).
- Wishnofsky M., 1958, Am J Clin Nutr 6:542–546 (Ursprung 3500 kcal/lb) (*).
- Mifflin M.D. et al., 1990, Am J Clin Nutr 51(2):241–247 (*).
- MacroFactor (Hersteller), Seiten "Expenditure", "Weight trend", "Expenditure V3": https://help.macrofactorapp.com/dashboard/expenditure , https://macrofactor.com/expenditure-v3/ . Prinzip öffentlich (TDEE = Aufnahme minus Änderung des gespeicherten Energiegehalts, aus Gewichtstrend), genaue Formeln nicht veröffentlicht. Genauigkeitsaussagen sind Herstellerangaben.

### 3) Evidenz und Grenzen
- Energiebilanz-Prinzip (Aufnahme − Speicheränderung = Verbrauch) ist physikalisch solide.
- 7700 kcal/kg (3500/lb) ist nur eine Näherung: Energiedichte hängt davon ab, ob Fett (~9400 kcal/kg) oder fettfreie Masse (~1800 kcal/kg) und Wasser wechseln; Hall und Thomas zeigen, dass die starre Regel für längere Zeiträume zu viel Gewichtsverlust vorhersagt (Verbrauch sinkt mit Gewicht, adaptive Thermogenese). Für 2–4-Wochen-Rückrechnung als TDEE-Schätzer ist 7700 brauchbar, Fehler wächst bei starker Zusammensetzungsänderung (Krafttraining + Diät).
- Größte Fehlerquelle: unvollständiges Essenslog (Unterschätzen der Aufnahme um 10–30 % ist bei Selbstangaben üblich (*)). Dann wird TDEE zu niedrig geschätzt.
- Keine peer-reviewte Validierung der MacroFactor-Genauigkeit gefunden; Prinzip plausibel, Zahlen Herstellerangaben.
- Fehlergröße typisch mehrere hundert kcal/Tag in kurzen Fenstern (Größenordnung, nicht aus Studie).

### 4) Kennzeichnung in der App
"Geschätzter Tagesverbrauch aus deinem Gewichtstrend und deinem Essenslog. Je vollständiger du loggst, desto besser. Das ist eine Schätzung (±200–300 kcal und mehr), kein Messwert." Trend statt Tageswert zeigen. Keine Zusage "du verlierst X kg bis Datum". Kein Angebot unter Mindestkalorien; Altersgrenze, Schwangerschaft, Essstörungs-Hinweis.

---

## I) Alkohol: Schlaf und HRV

### 1) Formel / Regel
```
g_alk   = Getränke * Gramm_pro_Getränk          # Standard ~10 g reiner Alkohol (z. B. 0.33 l Bier 5 %: ~13 g; 0.2 l Wein 12 %: ~19 g; 4 cl 40 %: ~13 g -> Nutzer wählt Getränk/Menge)
dose    = g_alk / Körpergewicht_kg              # g/kg
Kategorie (Pietilä 2018): niedrig ≤ 0.25 | mittel > 0.25-0.75 | hoch > 0.75 g/kg
# Persönlicher Effekt (nur Anzeige, keine Kausalität):
Bedingung: >=5 Nächte mit Alkohol-Tag UND >=10 ohne, im letzten 90 Tagen
delta_m = median(m_alk) - median(m_ohne)        # m = HRV, Schlafpuls, Schlafdauer
Anzeige: "In deinen Daten: HRV in Nächten nach Alkohol im Mittel -X % (n=Y)"
Hinweis-Regeln: Alkohol logged -> Auffälligkeits-Hinweise (D) mit Grund "Alkohol" versehen; Erholungsindex nicht als "krank" lesen.
```
Erwartete Richtung (Beleg): höherer Schlafpuls, niedrigere HRV (v. a. erste Schlafstunden), fragmentierter Schlaf in 2. Nachthälfte, REM-Unterdrückung. Zeitpunkt: mehr Abstand zum Schlafen = weniger Effekt (allgemein, nicht quantifiziert).

### 2) Quellen
- Pietilä J. et al., 2018, JMIR Ment Health 5(1):e23 (Acute effect of alcohol intake on cardiovascular autonomic regulation during the first hours of sleep, n=4098, Firstbeat). PMID 29549064, doi 10.2196/mental.9519. Ergebnis: dosisabhängig mehr sympathische, weniger parasympathische Regulation; "physiologischer Erholungszustand" sank im Mittel um 9,3 / 24,0 / 39,2 Prozentpunkte bei niedriger/mittlerer/hoher Dosis (Gruppen s. o.).
- Ebrahim I.O. et al., 2013, Alcohol Clin Exp Res 37(4):539–549 (Alcohol and sleep I: effects on normal sleep). PMID 23347102.
- (Optional vertiefend) Colrain I.M. et al., 2014, Alcohol and sleep II (*).

### 3) Evidenz und Grenzen
- Mechanistisch und aus Laborstudien gut belegt (Schlaflatenz kürzer, REM-Verlust, Fragmentierung später in der Nacht).
- Pietilä 2018: groß (n=4098), Realwelt, Within-Person-Vergleich; aber Selbstauskunft Alkohol, Beobachtung, nur erste 3 h Schlaf ausgewertet, Firstbeat-Algorithmen proprietär, überwiegend finnische Erwerbstätige.
- Wirkung stärker bei Jüngeren und bei niedrigem Schlafpuls; Training schützt nicht.
- Keine Aussage zu "unbedenklicher Menge".

### 4) Kennzeichnung in der App
"Alkohol drückt bei den meisten Menschen die Schlaf-Erholung, auch schon bei kleinen Mengen (Studie, n=4098). Deine eigene Daten-Auswertung ist eine Beobachtung, kein Beweis." Kein Moralisieren, kein "Alkoholtest"-Anschein, keine Fahrtüchtigkeitsaussagen.

---

## J) Koffein: Halbwertszeit und Schlaf

### 1) Formel / Regel
```
h = 5.0 h                                  # Halbwertszeit Standard (Spanne 3-8 h), anpassbar
C(t) = sum_i dose_i * 0.5 ** ((t - t_i) / h)       # Rest-Koffein in mg (Einkompartiment, Absorption vernachlässigt)
residual_at_bed = C(bedtime)
LIMIT = 33 mg                               # kalibriert auf Gardiner 2023: 107 mg -> >=8.8 h, 217.5 mg -> >=13.2 h  (ergibt ~32 und ~35 mg bei h=5)
cutoff_hours(dose) = h * log2(dose / LIMIT)  # z. B. 100 mg -> ~8.1 h, 200 mg -> ~13.1 h
# Anzeige: "Letzter Kaffee (100 mg) bis ca. HH:MM, um bis zum Schlafen ≤ ~30 mg im Körper zu haben"
# Faktoren (Halbwertszeit anpassen, wenn Nutzer es angibt):
#   Rauchen: kürzer (~3 h) | orale Kontrazeptiva: ca. doppelt | Schwangerschaft: deutlich länger | Lebererkrankung: länger | CYP1A2-Genetik
# Richtwerte Koffein (mg, grob; Produkte schwanken): Espresso 1 Shot ~60-80 | Filterkaffee 250 ml ~100 (80-140) | schwarzer Tee 250 ml ~30-50 | Cola 330 ml ~30-40 | Energy 250 ml ~80 | Pre-Workout 1 Portion ~200+
# Tageslimit: 400 mg/Tag Erwachsene, Einzeldosis 200 mg, in Schwangerschaft 200 mg/Tag (EFSA 2015)
```

### 2) Quellen
- Drake C. et al., 2013, J Clin Sleep Med 9(11):1195–1200 (Caffeine effects on sleep taken 0, 3, or 6 hours before going to bed). PMID 24235903, doi 10.5664/jcsm.3170 (*DOI). Ergebnis (aus Erinnerung, Abstract nicht erneut geprüft): 400 mg auch 6 h vor dem Schlafen verringerte objektiv die Schlafzeit um ca. 1 h; Probanden bemerkten es subjektiv kaum.
- Gardiner C. et al., 2023, Sleep Med Rev (Systematic review + Meta-Analyse, 24 Studien): Koffein reduziert Gesamtschlaf −45 min, Schlafeffizienz −7 %, Einschlaflatenz +9 min, WASO +12 min, Tiefschlaf −11 min; Empfehlung Kaffee (107 mg) ≥8,8 h, Pre-Workout (217,5 mg) ≥13,2 h vor dem Schlafen. PMID 36870101.
- Gardiner C. et al., 2024, Sleep, Dose-and-timing RCT (n=23 Männer): 100 mg bis 4 h vor Bett ohne Effekt; 400 mg verzögerte Einschlafen innerhalb 12 h, mehr Fragmentierung innerhalb 8 h; subjektive Qualität sank erst bei 400 mg vier Stunden vor Bett (PMID nicht bestätigt).
- Blanchard J., Sawers S.J., 1983, Eur J Clin Pharmacol 24:93–98 (Halbwertszeit ca. 5 h, große Streuung). PMID 6832208.
- Nehlig A., 2018, Pharmacol Rev 70(2):384–411 (interindividuelle Unterschiede im Koffeinstoffwechsel). PMID 29514871.
- EFSA Panel on Dietetic Products, 2015, EFSA J 13(5):4102 (Safety of caffeine) (*).

### 3) Evidenz und Grenzen
- Gut: Koffein verschlechtert Schlaf dosis- und zeitabhängig (Meta-Analyse + RCTs). Halbwertszeit ~5 h Mittelwert, individuell 2–10 h.
- Dünn: Der LIMIT-Wert (33 mg) ist aus nur zwei Datenpunkten der Meta-Analyse abgeleitet (Heuristik). RCT-Daten (n=23 Männer, 100/400 mg) passen grob, reichen aber nicht für Frauen, Ältere, Gewohnheitstrinker, Genetik. Metaanalyse mischt Studiendesigns (viele kleine Studien).
- Subjektive und objektive Wahrnehmung weichen ab: Nutzer unterschätzen den Effekt.
- Koffeingehalt der Getränke streut stark (Röstung, Zubereitung).

### 4) Kennzeichnung in der App
"Richtwert: Koffein bleibt im Schnitt ~5 Stunden halb im Körper, bei dir kann es 3–8 h sein. Letzter Kaffee-Zeitpunkt = Empfehlung (Studienlage + Rechenmodell)." Nutzer kann Gewohnheit anpassen; keine Aussagen zu Gesundheitsrisiko. Warnhinweis Schwangerschaft/Herzerkrankung.

---

## K) Nickerchen im Schlafbedarf

### 1) Formel / Regel
```
# Nap NICHT 1:1 auf Nachtschlaf anrechnen. Für Erwachsene zählt NSF-Bedarf pro 24 h, aber Naps erholen v. a. Wachheit, nicht alle Defizitfolgen.
nap_credit_h = 0.5 * min(nap_min, 90) / 60            # HEURISTIK; max 0.75 h/Tag; nur Naps >= 10 min (Wearable-Erkennung unsicher)
# Für Kinder <=5 J (AASM-Bereiche inkl. Naps): Naps voll in 24h-Summe zählen.
Empfehlung (Fenster):
  kurz: 10-20 min, vor ca. 15 Uhr -> schnelle Wachheit, wenig Trägheit (Brooks 2006: 10 min am besten; 30 min -> Schlafträgheit direkt danach)
  länger: 30-60 min -> Nutzen nach >1 h (Mesas 2023); Schlafträgheit einplanen (~15-30 min)
  Wecker auf 20-30 min stellen
Nap nach ~16 Uhr oder > 60 min -> Hinweis "kann das Einschlafen heute Abend verzögern"; bei Schlafproblemen (Insomnie) Naps sparsam
Bei akuter Schlafschuld: 1 Nap/Tag als Brücke ok, aber Nachtbedarf nicht senken (need bleibt)
```

### 2) Quellen
- Milner C.E., Cote K.A., 2009, J Sleep Res 18(2):272–281 (Benefits of napping in healthy adults: nap length, time of day, age, experience). PMID 19645971.
- Brooks A., Lack L., 2006, Sleep 29(6):831–840 (A brief afternoon nap following nocturnal sleep restriction: which nap duration is most recuperative?). PMID 16796222. Ergebnis: 10-min-Nap sofortige Verbesserungen bis ~155 min, 30-min-Nap erst Beeinträchtigung (Trägheit), dann Verbesserung.
- Mesas A.E. et al., 2023, Br J Sports Med 57:417 (Daytime napping and sport performance: SR + MA, 22 RCTs, 291 Männer). PMID 36690376. Ergebnis: Nap nach normaler Nacht oder Teil-Entzug verbessert Kognition, Leistung, senkt Fatigue; Nutzen am größten bei 30–<60 min und >1 h zwischen Aufwachen und Test.
- Tietzel A.J., Lack L.C., 2001, Sleep 24(3):380–385 (Short-term benefits of brief and long naps following sleep restriction) (PMID nicht geprüft).

### 3) Evidenz und Grenzen
- Gut belegt: kurze Naps verbessern akute Wachheit/Leistung nach Schlafmangel.
- Dünn: Wie viel ein Nap "Schlafschuld" abbaut, ist nicht quantifiziert (unser 0,5-Faktor ist Heuristik). Studien meist junge Männer, Labor, einzelne Naps; Langzeit-Gesundheitsassoziationen von Naps (Mortalität) sind beobachtend und confounded.
- Wearables erkennen kurze Naps und deren Dauer ungenau.
- Nap-Timing und Chronotyp interagieren (späte Typen schlafen abends später ein).

### 4) Kennzeichnung in der App
"Ein kurzer Nap hilft gegen Müdigkeit, ersetzt aber keine Nacht. Wir rechnen ihn nur zum Teil an (Schätzung)." Wenn Nap erkannt: "Nap erkannt (Schätzung), bitte bestätigen" bei Unsicherheit.

---

## Zusammenfassung: Evidenz-Ampel pro Thema

| Thema | Evidenz | Hauptlücke |
|---|---|---|
| A Schlafbedarf nach Alter | stark (Populationsbereiche) | Individuum nur grob |
| B Schlafschuld | mittel (Mechanismus), Formel Heuristik | keine validierte Stunden-Formel |
| C Zyklen / Chronotyp | Zyklen schwach als Planungsregel; MCTQ gut | Zykluslänge streut, Smart-Alarm-Nutzen unklar |
| D Frühwarnung | Signal vorhanden, Nutzen offen | Spezifität fehlt, Fehlalarme, keine RCTs |
| E ACWR/Banister/TRIMP | umstritten (ACWR), Banister Modell | Verletzungsprognose nicht belegt, Freizeitsport kaum untersucht |
| F HRV-Training | mittel-schwach, Effekte klein | Schwellen Konvention, Apple liefert SDNN |
| G Stress/Resilienz | schwach individuell | unspezifisch, keine Resilienz-Validierung |
| H Adaptive TDEE | Prinzip solide, Genauigkeit unbelegt | Logging-Fehler, 7700-Näherung, keine Validierung der Hersteller |
| I Alkohol | stark qualitativ, Dosisangaben dünn | Selbstauskunft |
| J Koffein | gut | LIMIT-Wert Heuristik aus 2 Punkten |
| K Naps | gut für akute Wachheit | Anrechnung auf Schlafschuld nicht quantifiziert |

Offene Prüfpunkte (mit `(*)` oben): Wishnofsky, Hall 2008 (Energiedichte), Mifflin 1990, Phillips 2017 (SRI), Billman 2013, Leys 2013, Page 1954, Banister/Calvert 1975/1976, EFSA 2015, DOI-Angaben zu Hirshkowitz und Drake; PMIDs fehlen für Pejovic 2013, Gardiner 2024, Cajochen 2023, Tietzel 2001. Medizinisch/juristisch gegenlesen lassen, bevor Texte in die App gehen.
