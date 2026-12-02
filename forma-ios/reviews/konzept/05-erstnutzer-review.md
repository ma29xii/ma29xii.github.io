# 05 Erstnutzer-Review: Forma 2.0 (Stand uncommitteter Quellcode, 2. Dezember 2026)

Rolle: Designer-Session, nur gelesen. Nichts geändert, nichts committet.
Blickwinkel: eine Person, die die App noch nie gesehen hat und sie durch den Code "benutzt".

Grundlage und Grenzen (bitte zuerst lesen)
- Gelesen wurde der Quellcode von Today, Food, Health (inkl. `HealthAgeOrb`, `OrbMotion`), Coach (Pille, Chat, `CoachOrb`, Anruf), Einstellungen, `FormaStarfield`, Schlafplan (`EveningLanding`), Training (`TrainingView`, `TrainingHero`), `NextOnlyCard`, dazu `02-redesign.md`, `03-umsetzungsplan.md`, `04*`-Prüfberichte und die Stand-Dateien.
- Es gibt keinen Xcode, nichts wurde kompiliert, es lief kein Screenshot-Rundgang auf dem neuen Stand. Alles unten ist also "so steht es im Code", nicht "so sieht es aus". Wo ich Aussehen oder Gefühl beurteile, ist das eine Lesung des Codes und trägt die Kennzeichnung "Hypothese".
- Änderungsumfang laut `git`: 49 geänderte Dateien (1.239 Zeilen neu, 2.343 gelöscht) plus rund 40 neue Dateien, alles uncommittet. Rund 630 Testfunktionen stehen im Repo, keine davon lief auf diesem Stand.
- Keine erfundenen Features: Jede Funktion unten lässt sich auf eine Datei zurückführen. Was das Konzept versprach, aber im Code fehlt, steht in einem eigenen Abschnitt.

---

## 1. Erster Eindruck und Aufbau

### Der allererste Start
Ein Bildschirm: drei sich füllende Ringe (Sleep, Recovery, Strain), die Zeile "Jeden Morgen wissen, was heute passt." und zwei Wege: "Mit Google Health verbinden" oder "Erst mit Beispieldaten ansehen" (`OnboardingView`). Das ist ruhig und klar.

Ehrlich für einen Fremden: Die App kennt als echte Datenquelle nur Google Health. Es gibt im ganzen Code keinen HealthKit-Import. Wer keinen Google-Health-Zugang hat, sieht nur Beispieldaten. Das ist kein Designfehler, aber die erste Hürde, und der Startbildschirm sagt es nicht.

### Aufbau nach dem Start
Drei Reiter in der System-Tab-Leiste (Liquid Glass, iOS 26): **Today, Food, Health** (Symbole `circle.circle`, `fork.knife`, `heart`). Die Leiste minimiert beim Hinunterscrollen (`tabBarMinimizeBehavior(.onScrollDown)`).

Darüber sitzt eine Glas-Pille **"Frag den Coach"** (Funkel-Symbol), eingehängt als `tabViewBottomAccessory`. Sie ist auf jedem Reiter da. Tippen öffnet den Coach als Vollbild mit Zoom aus der Pille. Gedrückt halten öffnet ein Menü mit zwölf Schnellaktionen in zwei Gruppen (Essen: scannen, tracken, planen, Wasser, Fasten, Gewicht; Körper: Training starten, Fitness, Stimmung, Koffein, Atmen, Schlafplan).

Oben rechts auf jedem Reiter: der Profilknopf, der die Einstellungen als Blatt öffnet.

Das heißt konkret: Das Konzept "Eigenes Dock mit Logo" wurde nicht gebaut. Gebaut wurde Plan B (native Tab-Leiste plus Zubehör-Pille). Today ist ein sichtbarer Reiter, das Plus-Menü ist weg (`PlusMenu.swift` gelöscht).

### Was sieht man zuerst (Today)
Von oben nach unten (`TodayView`):
1. Status oder Beispieldaten-Hinweis.
2. Kopf: Recovery groß in der Mitte (bis 184 pt), Strain links und Sleep rechts als kleinere Ringe. Jeder Ring öffnet seine Detailseite. Bei großer Schrift stapelt der Kopf.
3. "Jetzt"-Streifen: bis zu drei Glas-Chips, nur wenn eine Regel greift.
4. Tagesfluss: ein 24-Stunden-Band mit Schlaf, Training, Stressphasen, Mahlzeiten und einem Jetzt-Strich.
5. Kacheln (Standard): Coach-Zeile, Health Monitor, Stress Monitor, Energie, Heutiges Essen, Schlafplan, Wasser, Schritte, dazu der Wochenrückblick, der nur Sonntagabend bis Montagmittag erscheint. Alles weitere liegt hinter "Anpassen".

Erster Eindruck, Hypothese: ruhig, dunkel, wenige Farben, große Zahlen. Das Konzept "eine Hauptsache pro Moment" ist im Kopf (Recovery) erfüllt. Darunter wird es dichter: Streifen, Band, sieben bis acht Karten. Für einen Fremden fehlt eine Zeile, die sagt, was die drei Ringe bedeuten.

### Der Faden, der im Aufbau fehlt
Ein Fremder sucht nach "Training". Es gibt keinen Reiter, keine Karte auf Today, keinen Chip. Der einzige sichtbare Weg ist das Halten der Coach-Pille. Details in Abschnitt 4, Punkt 1. Das ist der größte Bruch zwischen Konzept und Code.

---

## 2. Bereich für Bereich

### 2.1 Today

Was man sieht und kann
- Ringe antippen, Kacheln antippen (jede öffnet ein Detail), nach unten ziehen zum Aktualisieren, ganz unten "Anpassen".
- Lange auf den Kopf drücken: Menü mit "Aktualisieren" und "Nur das Nächste" (schaltet den Fokus-Modus).
- Tagesfluss antippen (Band oder Legende): öffnet Schlaf, Training (Strain-Detail) oder Stress; die Marke "Essen" wechselt zu Food.
- "Jetzt"-Chips: Regeln aus Uhrzeit und Tag (`NextActionRules`): 5 bis 11 Uhr ohne Gewicht: "Gewicht wiegen"; ab 11 Uhr ohne Mahlzeit: "Essen eintragen"; nach dem Training: "Eiweiß nach dem Training"; 10 bis 20 Uhr unter 1 Liter Wasser: "Wasser trinken"; ab 21 Uhr: "Zur Ruhe kommen" (Atemübung). Höchstens drei.

Was neu ist
- "Jetzt"-Streifen (`NextActionStrip`), Tagesfluss (`DayRiver`), Modus "Nur das Nächste" (`NextOnlyCard`, `TodayNextOnly`), verzeihende Serie (`GoalStreak ... forgiving: true`), neuer Standard von sieben Kacheln mit Speicherschlüssel v3 und Übernahme der alten Anordnung.
- Strain-Farbe jetzt überall aus einer Quelle (`ColorRoles`).
- Der Schein oben im Hintergrund nimmt weiter die Recovery-Farbe an.

Was stark ist
- Der Tagesfluss ist eine gute Idee: ein Band erzählt den Tag, jede Marke ist ein Tippziel mit 44-pt-Legende und VoiceOver-Wert ("Schlaf: 1, Training: 1 ...").
- "Nur das Nächste" ist ruhig gedacht: eine Aktion, "2 Min", ein Band "Noch 40 Min bis Bettzeit" (nur in den letzten drei Stunden), eine Belohnung ohne Vorwurf ("Erledigt. 3 Tage am Stück, ein freier Tag ist eingeplant.").
- Die Regeln sind reine Funktionen und testbar (`NextActionRules`, `NextOnlyRules`).

Was unfertig, unklar oder riskant wirkt
- "Nur das Nächste" ist nur über langes Drücken auf den Kopf erreichbar, und "Anpassen" erwähnt es nicht. Wer den Modus braucht (der Plan nennt ihn ausdrücklich ADHS-freundlich), findet ihn nicht von allein.
- In `NextOnlyCard` setzt der Tipp `done = true` sofort, bevor die Aktion erledigt ist. Bricht man das Blatt (Gewicht, Wasser, Atmen) ab, steht trotzdem "Erledigt. Gut gemacht." Die Belohnung belohnt dann das Antippen, nicht die Handlung. Und die Karte zeigt danach nicht die nächste Aktion, sondern bleibt auf "Erledigt".
- Die Regeln sind simpel: "Wasser trinken" erscheint von 10 bis 20 Uhr, bis ein Liter erreicht ist. Wer sein Wasser nicht in der App protokolliert, sieht den Chip den ganzen Tag. Ein Dauer-Chip wird zur Tapete.
- Kein "Training"-Chip: Die Regeln kennen Training nur als Bedingung ("Eiweiß nach dem Training"), nie als Vorschlag.
- Der Wochenrückblick, das Morgen-Briefing und viele Kacheln (Bereit für, Körpersignale, Schlafschuld, Erholte Zeit, Serie) sind standardmäßig versteckt. Das ist richtig für Ruhe, bedeutet aber: Wer nicht in "Anpassen" schaut, kennt sie nie.

### 2.2 Food

Was man sieht und kann (`FoodHomeView`)
- Oben ein großer Kalorienring mit der Zahl "kcal übrig" (oder "kcal zu viel" in der Warnfarbe), darunter drei Makro-Ringe (Protein, Kohlenhydrate, Fett). Geplantes liegt als blasser Bogen hinter dem Gegessenen. Antippen öffnet die Ziele.
- Eine Kapsel mit zwei Hälften: Wasser (Tippen = +250 ml, Halten = Wasser öffnen oder letztes Glas entfernen) und Fasten (zeigt "noch 13:20" oder "Ziel erreicht").
- "Wie gestern" und "Häufig": Chips, die einen früheren Eintrag per Tipp erneut eintragen.
- Mahlzeiten (Frühstück, Mittag, Abend, Snack; bei einer Mahlzeit am Tag "Hauptmahlzeit") mit getrennten Summen "erfasst" und "geplant" und einem Plus je Mahlzeit.
- Einträge: Wischen löscht, langes Drücken löscht, geplante Gerichte sind gestrichelte Geisterzeilen, ein Tipp trägt sie als gegessen ein.
- Unten schwebt das Erfassen-Feld "Was hast du gegessen?" mit Kamera- und Barcode-Symbol.
- Fußzeile: Gewicht, Plan, Einkauf.

Was neu ist
- Das ganze Layout (Ringe, Mahlzeitenabschnitte, Erfassen-Feld, Wasser-Fasten-Kapsel), Foto-Karten, Geisterzeilen, Portionsregler (0,5 bis 2 in Vierteln mit Rast-Haptik, im Eintragsblatt), getrennte Foto-Freigabe, Fotos lokal im App-Container mit Aufräumen beim Löschen.

Was stark ist
- Es gibt endlich einen Held (der Ring), ein Budget, das man sofort versteht, und eine klare Hauptaktion unten.
- Ehrlichkeit bei Lücken: "≥ 420" statt falscher Genauigkeit, "–" statt Null, wenn nichts bekannt ist.
- Geplant und gegessen sind sichtbar getrennt, auch in der Sprachausgabe.

Was unfertig, unklar oder riskant wirkt
- Das "Bildtagebuch" aus dem Konzept ist nur halb da. Eine Bildkarte entsteht ausschließlich, wenn ein Eintrag per Foto-Erkennung angelegt wurde. Alle anderen Einträge (Suche, Barcode, "Wie gestern") bleiben schmale Textzeilen. Im Alltag sieht Food also weiterhin überwiegend wie eine Liste aus. Das war Maxis Kritik seit Wochen.
- Fehler in der Foto-Karte (Datenlogik): Das Foto hängt nur am ersten Eintrag einer Aufnahme (`entries.first?.photoFile`). Zeigt das Foto einen Teller mit drei Dingen, erscheint die große Bildkarte nur mit Name und kcal des ersten Dings, die zwei anderen als Textzeilen. Die Karte erzählt dann eine falsche Zahl zum Bild.
- Ersterlebnis Foto: Fehlt die Freigabe, steht "Freigabe fehlt ... Erlaube das zuerst im Coach." und kein Knopf. Wer das Foto-Symbol zuerst antippt, landet in einer Sackgasse und muss erraten, dass er im Coach eine Frage stellen und den Dialog bestätigen soll. Das ist der Hauptweg, mit dem das Konzept wirbt, und er hat keinen direkten Einstieg.
- Unten stapeln sich auf Food drei Dinge: das Erfassen-Feld (Glas), die Coach-Pille (Glas) und die Tab-Leiste (Glas). Hypothese: Das wird eng, und es verletzt die eigene Regel "Glas nie auf Glas" optisch (zwei Glaskapseln übereinander, jede einzeln korrekt). Nur auf dem iPhone beurteilbar.
- Wasser tippt +250 ml in einem Rutsch, das Entfernen liegt hinter dem Halten. Das ist schnell, aber ein Fehltipp ist nicht sichtbar rückgängig zu machen, außer man kennt das Menü.
- Die Liste ist ein SwiftUI-`List` mit versteckten Trennlinien. Das Konzept sah "Wischen, Ziehen zwischen Mahlzeiten" vor. Ziehen gibt es nicht.

### 2.3 Health und der Health-Age-Orb

Was man sieht und kann (`HealthView`)
- Ganz oben der **Health-Age-Orb**: ein Kreis aus 3.200 Partikeln mit großer Zahl (Alter), "Health Age" und dem Abstand zum echten Alter ("1,4 Jahre jünger", in Grün oder warmem Orange). Bei unsicherem Geburtsdatum steht "etwa" davor, bei schwacher Datenlage ganze Jahre statt Dezimalen.
- Antippen öffnet die Details mit Zoom-Übergang.
- Darunter die Zeile des **Jahre-Kontos**: "Heute −0,03 Jahre · Schlaf, Schritte" (nur wenn heute und gestern belastbar sind).
- "Beiträge zur Health Age": bis zu fünf Chips mit Jahren je Faktor, nach Wirkung sortiert, die gestaffelt hereinkommen.
- **Sechs Vitalkapseln in einer Reihe** (Atmung, Ruhepuls, HRV, SpO₂, Hauttemperatur, Schlaf): senkrechter Balken, Wert, Einheit, Symbol; Farbe nur bei Abweichung.
- Danach die Messwert-Kacheln mit Verlauf, "Anpassen" unten.
- Scrollt der Orb nach oben weg, schrumpft und verblasst er, und eine Mini-Kugel mit der Zahl erscheint in der Navigationsleiste (ab 170 pt).

Wie der Orb sich verhält (aus `HealthAgeOrb`, `OrbMotion`)
- Drei Tiefenschichten verschieben sich bei Geräteneigung gegeneinander (innen am weitesten, 5 Prozent des Radius), der Kreis streckt sich minimal in Neigungsrichtung, ein Lichtreflex wandert gegen die Neigung. Eine gedämpfte Feder glättet, die Ruhelage wandert über fünf Sekunden mit, eine Totzone von 0,02 schluckt Zittern.
- Ruheatmung: ein Zug alle neun Sekunden, Skalierung unter 1 Prozent.
- Farben nach Stimmung: Grün jünger, warm älter, Grau ohne Wert.
- Pausiert bei "Bewegung reduzieren", im Hintergrund und wenn weniger als 15 Prozent sichtbar sind.

Was neu ist: der gesamte Neige-Orb, Jahre-Konto, Kopf-Kollaps mit Mini-Kugel, die sechs Kapseln als Standard (vorher Karten), Faktoren nach Wirkung.

Was stark ist
- Der Orb ist das schönste Stück Code der App: sparsam (Pfade einmal gebaut, pro Bild nur drei Schichten verschoben), mit sauberen Aus-Zweigen und deterministischen Partikeln. Hypothese: Auf dem iPhone wirkt er wie ein ruhiger Planet, nicht wie Dekoration.
- Ehrlichkeit: "etwa", ganze Jahre bei geringer Sicherheit, "Faktoren, die BodyAge wirklich berechnet hat".
- Das Jahre-Konto macht aus einem trägen Wert etwas Tägliches ("ein guter Tag zählt").

Was unfertig, unklar oder riskant wirkt
- Das Konzept versprach: Finger berührt den Orb, Partikel weichen aus und federn zurück. Im Code gibt es keine Berührungsreaktion. Der Orb reagiert nur auf Neigung.
- Die Kugel ist nicht berührbar im Sinn von "Haptik am Alter" (nur ein Zoom-Übergang).
- Scheingenauigkeit: "−0,03 Jahre" ist 11 Tage. Eine Zahl dieser Größe aus einem Tag Daten sieht präziser aus, als sie sein kann. Die Schwelle liegt bei 0,005 Jahren, das ist sehr fein.
- Der Orb hat eine eigene `OrbMotion()`, der Sternenhimmel nutzt `FormaTiltHub`. Es laufen also zwei Bewegungsmanager, obwohl der Plan "ein gemeinsamer" verlangte. Nur ein Bewegungssensor-Thema, aber ein Akku-Thema.
- Der "Beleg"-Gedanke (zeige deine Datengrundlage) gilt im Coach, nicht hier: Der Orb sagt nicht, auf wie vielen Tagen das Alter beruht, außer indirekt über die Dezimalstelle.

### 2.4 Coach: Chat und Anruf

Chat (`CoachView`)
- Vollbild, öffnet mit Zoom aus der Pille. Oben der Orb (150 pt vor der ersten Frage, 84 pt im Gespräch), darunter vor der ersten Frage das Startpanel: Tageskarte (Recovery, Strain-Ziel, Schlafbedarf, ein Tagessatz), vier Frage-Chips, "Essensplan für morgen", und ein Trainingsvorschlag zum Übernehmen oder Ablehnen.
- Antworten laufen Wort für Wort ein (Streaming: Anthropic, OpenAI als Rückfall, bei Ausfall eine lokale Antwort mit Hinweis). "Denkt nach" zeigt drei pulsierende Punkte, während der Antwort sitzt ein Punkt am Ende. Es gibt Markdown, Kopieren, Vorlesen und einen Stopp-Knopf.
- Unter einer Antwort: der **Beleg**-Chip. Antippen zeigt die Tageswerte, auf die sie sich stützt (Name und Wert).
- Über der Eingabe: der **Kontext-Chip** ("Kontext: Today/Food/Health", entfernbar). Er schickt nur einen Satz mit, von welcher Seite man kommt.
- Eingabe: Foto, Textfeld, rechts ein Knopf, der je nach Lage Senden, Stoppen oder Anrufen ist (Wellen-Symbol).
- Schnelleingabe: "Wasser 500", "Gewicht 82,4", "Kaffee", "Timer 10 Minuten" werden erkannt und als Karte gezeigt (Speichern, Ändern, Verwerfen). "2 Eier und Toast" öffnet die Tracker-Suche, weil der Coach die Nährwerte nicht kennt. "Merk dir: ..." speichert lokal.
- Verlauf und Gedächtnis (Uhr-Symbol), Neuer Chat (Stift).
- Datenschutz: Vor der ersten Online-Frage fragt ein Dialog, was genau gesendet wird (Tageswerte, persönlicher Kontext, Fotos, Verlauf) und an wen (Anthropic, Rückfall OpenAI). Alternative "Nur lokal antworten". Ohne Schlüssel oder Zustimmung antwortet eine lokale Engine.

Anruf (`CoachCallView`, `CoachVoiceSession`, `CoachCallMachine`)
- Start: Tipp auf den Orb oben oder auf das Wellen-Symbol in der Eingabe. Danach fragt iOS nach Mikrofon und Spracherkennung (Texte stehen in der `Info.plist`).
- Vollbild: Orb mit 300 pt, Titel ("Ich höre zu", "Ich denke nach", "Ich spreche", "Stumm"), Untertitel mit dem erkannten Text (abschaltbar), Laufzeit oben, drei runde Knöpfe: Stumm, Untertitel, Auflegen (roter Hörer).
- Ablauf: Man spricht, nach 0,8 Sekunden Stille geht der Text an den Coach, die Antwort läuft im Chat dahinter ein, wird vorgelesen (`AVSpeechSynthesizer`, de-DE), dann hört der Coach wieder zu. Dazwischenreden stoppt die Stimme (Barge-in: Pegel über 0,5 für acht Pegelbilder). Tipp auf die Kugel unterbricht ebenfalls.
- Endet von selbst mit Hinweis bei einer Unterbrechung (Telefonat, Siri) und beim Wechsel in den Hintergrund. Kein Hintergrund-Audio.

Der Orb (`CoachOrb`)
- Eine Glaskugel in Forma-Grün mit drei treibenden weichen Formen, Lichtreflex, Schein. Der Rand glüht in der heutigen Recovery-Farbe. Beim Zuhören wächst die Bewegung mit der Lautstärke, beim Denken dreht sie schneller und färbt sich warm, beim Sprechen gibt jedes gesprochene Wort einen Impuls (`willSpeakRange`), beim Absenden und beim Start der Antwort läuft ein einzelner Ring vom Rand. Bei "Bewegung reduzieren" steht er still und wechselt nur Größe und Farbe.

Was stark ist
- Die Idee, dass der Orb die Tagesform trägt (Randfarbe = Recovery), ist Forma-eigen und nicht kopiert.
- Ein sauber getrennter Zustandsautomat (`CoachCallMachine`) mit Tests und eine Engine-Schnittstelle (`CoachCallEngine`), sodass ein Echtzeitdienst die Stimme später ersetzen kann.
- Sorgfalt im Datenschutz: der Dialog benennt die Felder, Widerruf bricht laufende Anfragen ab, frühere Nachrichten werden dann nie mehr mitgeschickt.
- Ehrliche Rückfälle: Ohne Netz oder Schlüssel antwortet der Coach lokal und sagt das.

Was unfertig, unklar oder riskant wirkt
- Der Coach spricht erst, wenn die Antwort vollständig im Chat angekommen ist (`phase == .idle` löst `speakLastReply` aus). Bei längeren Antworten sieht man im Anruf "Ich denke nach", während der Text hinter dem Vollbild schon läuft. Das ist keine Konversation in Echtzeit, sondern Frage, Pause, Vortrag. Das Konzept versprach "wirklich live".
- Die Stimme ist die Systemstimme ohne Auswahl einer hochwertigen Variante. Hypothese: Sie klingt neben dem sehr lebendigen Orb deutlich mechanisch. Der Orb verspricht mehr, als die Stimme hält.
- Datenschutz-Lücke: `requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition`. Ist die Erkennung auf dem Gerät nicht verfügbar, läuft sie stillschweigend über Apples Server. Der Plan nannte "auf dem Gerät, Audio verlässt das iPhone nicht" als Entscheidung. Der Zustimmungsdialog erwähnt Apple-Spracherkennung nicht.
- Im Tab "Coach" gibt es nur den Anruf, kein reines Diktieren. Das Wellen-Symbol in der Eingabe startet immer den Anruf. Wer nur sprechen will, ohne dass vorgelesen wird, hat keinen Weg.
- Das Orb-Antippen im Chat ruft den Coach an. Es gibt kein sichtbares Etikett, nur ein VoiceOver-Label. Ein Fremder tippt zufällig und hat plötzlich die Mikrofon-Abfrage.
- Die Aktionskarten sind schmaler als das Konzept: Bestätigbar sind Wasser, Gewicht, Koffein, Timer, der Trainingsvorschlag und das Öffnen des Trackers für Mahlzeiten. `CoachAnswerCard` (Mini-Ring, Diagramm im Chat) fehlt. Der "Beleg" zeigt Textzeilen, keine Mini-Verläufe. Das 3-Tage-Experiment aus der Beleg-Idee gibt es im Coach nicht.
- Barge-in und Echo sind ungeprüft. Mit `setVoiceProcessingEnabled(true)` ändert sich das Eingangsformat; der Tap nimmt `inputNode.outputFormat(forBus: 0)` bereits vorher auf. Ob das auf dem iPhone ohne Formatfehler läuft, kann nur ein Gerät zeigen.
- Der Orb läuft mit bis zu 60 Bildern pro Sekunde, mit Unschärfe-Filter und additivem Mischen. Er pausiert nur bei "Bewegung reduzieren", nicht im Hintergrund, nicht bei Stromsparmodus, nicht bei verdecktem Bildschirm. Im Chat-Kopf läuft er auch im Ruhezustand mit niedriger Energie dauerhaft. Das widerspricht der eigenen Regel "nichts Dauerlaufendes".

### 2.5 Training

Was man sieht und kann
- Es gibt keinen Reiter und keine Karte auf Today. Man erreicht die Trainingsseite ("Fitness") über Halten der Coach-Pille, dann "Fitness" oder "Training starten", über die Aktionstaste oder Siri.
- "Training starten" startet sofort die dran-seiende Routine (die am längsten nicht benutzte) als Vollbild-Live-Training. "Fitness" öffnet ein Blatt mit Kacheln: Als Nächstes, Aktivitäten, Cardio, Krafttraining, Muskelgruppen, Routinen, Verlauf, Bibliothek ("Anpassen" wie auf Today).
- Die Karte **Als Nächstes** ist der neue Held: Strain-Ziel für heute mit Status ("Im Ziel", "Über dem Ziel"), Routinenname, "6 Übungen · 18 Sätze · ca. 55 min", eine Muskelkarte (Vorder- und Rückseite) der Hauptmuskeln der Routine, ein Erholungshinweis ("Brust noch belastet" oder "Alle Muskeln erholt"), die Coach-Anpassung für heute, "Routine starten", bei roter Recovery "Lockere Einheit", und "Freies Training".

Was neu ist: Die Muskelkarte im Held, die Dauerschätzung (45 s je Satz plus Pause, auf 5 Minuten gerundet), der Erholungshinweis. Live-Training, Routineneditor und Verlauf sind unverändert.

Was stark ist: Die Held-Karte beantwortet in einem Blick "Was, wie lang, bin ich bereit?". Die Dauer ist nachvollziehbar gerechnet. "Lockere Einheit" bei roter Recovery ist ein kluger kleiner Satz. Die Coach-Anpassung ändert nie die gespeicherte Routine.

Was unfertig, unklar oder riskant wirkt
- Die Auffindbarkeit (siehe Schwäche 1). Das Konzept sah eine Today-Karte "Als Nächstes" vor. Sie wurde nicht gebaut. Das Herzstück einer Fitness-App liegt hinter einer Geste.
- Das Konzept sah vor: Training-Dock im Live-Training mit großen Rädchen für Gewicht und Wiederholungen, "Satz mit dem Daumen", goldener Rekord-Schimmer. Davon ist nichts im Code. Das Live-Training ist der alte Stand.
- Die Muskelkarte ist im Held nur Anzeige (`allowsHitTesting(false)`), nicht Navigation. Das Konzept nannte sie "Navigation".
- Der Trainingsvorschlag im Coach ("Ein Satz weniger pro Übung") liegt im Startpanel des Chats, also nicht dort, wo man trainiert.

### 2.6 Schlaf (Schlafplan und Abend-Landebahn)

Was man sieht und kann
- Today-Kachel "Schlafplan": Bettzeit und Weckzeit, mit einem kleinen Chip **"Basis"** (geschätzt) oder **"Manuell"**. Gemessene Werte tragen keinen Chip.
- Der Plan rechnet jetzt immer: eigener Wert vor Messung vor Basisbedarf (`SleepPlanner.need`). Fehlende Aktivität oder weniger als vier Nächte lassen die Karte nicht mehr leer ("–").
- Im Detail (`SleepPlanView`): "Nächste Nacht" mit Chip, **"Abend"** mit drei Zeiten (Letzte Mahlzeit, Wind-down 45 Minuten vor der Bettzeit, Licht aus), die Woche mit bearbeitbaren Weckzeiten, und "Schlafbedarf" als Stepper in 15-Minuten-Schritten (5 bis 12 Stunden) mit "Automatisch".
- Der Abstand der letzten Mahlzeit (Standard 3 Stunden, zwischen 2 und 4) lernt aus Food-Log und Schlafwert: Mittel der Abstände aus der besseren Hälfte der Nächte, nur ab fünf Nächten. Die Bettzeit-Erinnerung (30 Minuten vorher) bleibt auch ohne Messdaten bestehen.

Was stark ist: Das ist der größte Fehler im Alltag, der behoben wurde ("Schlafplan nicht verfügbar"). Die Chip-Kennzeichnung ist ehrlich und ohne Fließtext. Die Abend-Landebahn passt zur Hauptmahlzeit-Idee.

Was unfertig, unklar oder riskant wirkt
- Das "Lernen" aus fünf Nächten ist Rauschen: Aus fünf Datenpunkten Mittelwert der besseren Hälfte zu bilden, ist keine Erkenntnis, auch wenn es auf 15 Minuten gerundet und auf 2 bis 4 Stunden begrenzt wird. Die Oberfläche sagt "Letzte Mahlzeit 19:30" ohne Hinweis, dass das ein Standardwert sein kann.
- Die Erinnerung für die letzte Mahlzeit liest den gelernten Wert aus dem Speicher, den nur `SleepPlanView.onAppear` schreibt. Wer die Seite nie öffnet, bekommt den Standardwert.
- Die Chips "Basis" und "Manuell" stehen nur auf der Karte, nicht im Coach oder in der Mitteilung.
- Der Schlaf selbst (Sleep-Ring und Detail) wurde nicht umgebaut. Neu ist nur der Plan.

### 2.7 Einstellungen (Profil)

Was man sieht und kann
- Titel "Profil": Foto und Name oben, Suchfeld, zwei Zeilen (Body, Erfolge), dann acht Bereiche mit Vorschau rechts: Darstellung (Designname mit Farbpunkt), Datenquellen, Mitteilungen, Coach ("Morgens an"), Food & Ziele, Training & Schlaf, Allgemein (Wochenstart), Datenschutz & Daten (Anzahl Freigaben). Unten "Health 1.0".
- Suche über ein statisches Verzeichnis: "Sterne" findet "Hintergrund" und springt hin, "Ampel" findet "Farben".
- **Darstellung**: fester Vorschaukopf (drei Ringe in den gewählten Farben und eine Kapsel), darunter einklappbare Bereiche mit Plus und Minus statt Pfeil: **Design** (Raster mit vier Spalten, zuerst acht, "Alle 28" gruppiert in Klassisch, Farbig, Verläufe), **Farben** (Akzent, Strain, Recovery, Sleep: je eine Zeile mit Farbpunkt, Tippen öffnet ein Popover mit zwölf Farben und "Eigene"; Recovery wählt einen Satz: Klassisch, Farbenblind-freundlich, Einfarbig, Eigene mit "Zu ähnlich"-Ablehnung und "Schwer lesbar"-Warnung), **Hintergrund** (Schalter "Sternenhimmel"), "Zurücksetzen".

Was neu ist: die ganze Hierarchie, die Suche, die einklappbaren Bereiche (Zustand wird gemerkt), die Vorschau, Recovery-Farben wählbar, Strain überall gleich, Widgets lesen dieselben Rollen.

Was stark ist: Die 470-pt-Wand ist weg. Die Vorschau ist ein echter Gewinn: man sieht die Wirkung, bevor man die Seite verlässt. Die Farbwahl ist übersichtlicher (vier Zeilen statt dreizehn Punkten). Die Ampel für Farbenblinde ist ein echtes Barrierefreiheits-Feature.

Was unfertig, unklar oder riskant wirkt
- Die Vorschau zeigt "das Dock" als Kapsel mit Punkt. Es gibt aber kein eigenes Dock, nur die System-Tab-Leiste. Die Vorschau stellt die App also leicht anders dar, als sie ist.
- "Food & Ziele" und "Training & Schlaf" sind fast leer (Ziele und Schlafplan als Link); "Coach" hat nur zwei Schalter (Morgen, Werte in der Mitteilung). Anbieter, Gedächtnis, Verlauf und Stimme, die das Konzept dort vorsah, stehen weiter im Coach-Chat. Wer sie sucht, findet sie hier nicht.
- Der Sternenhimmel erscheint doppelt: als Zeile in der Suche unter "Hintergrund" und als Schalter, der Schlüssel ist inzwischen derselbe. Die frühere Abweichung der Schalter-Schlüssel (Prüfbericht 04b) ist im Code behoben.
- Bereichsname und Seitentitel stimmen nicht überein: "Profil" oben, "Einstellungen" im Konzept, Fußzeile "Health 1.0". Die App nennt sich im Text "Health" (Fußzeile, Mikrofon- und Kamera-Hinweis, Fehlertexte), das Projekt heißt Forma. Für Fremde ist unklar, wie die App heißt.
- Die Mikrofon-Hinweise und die Foto-Freigaben sind sauber formuliert, aber die Freigaben sind auf drei Orte verteilt (Coach-Dialog, Foto-Sheet, Einstellungen → Datenschutz).

### 2.8 Hintergrund: Sternenhimmel und Fläche

- `FormaStarfield`: 56 feste Sterne, Deckkraft höchstens 30 Prozent, Funkeln aus einer Zeitformel (kein Zustand), Parallax höchstens 5 pt, 15 Bilder pro Sekunde, aus bei "Bewegung reduzieren", Stromsparmodus, Hintergrund und unsichtbar. Er hängt in `ScreenBackground`, liegt also hinter allen Bildschirmen. Schalter in Darstellung.
- Stark: sparsam, testbar (deterministische Positionen), sauber abschaltbar. Matte Karten verdecken ihn weitgehend, er scheint nur in den Zwischenräumen und im Kopf durch. Hypothese: sehr dezent, vielleicht zu dezent, um als "neu" aufzufallen.
- Risiko: Auf jedem Bildschirm läuft eine eigene Zeitleiste mit Canvas. Mehrere Reiter bleiben im Speicher. `MainActor.assumeIsolated` im Zeichenblock ist ein Swift-6-Risiko, das erst der Compiler klärt.
- Die Glasfläche (`FormaSurface`) und die Haptik-Tabelle (`FormaHaptic`) sind das Fundament: Glas mit Rückfall bei "Transparenz reduzieren" (deckende Fläche mit Kontur) und "Kontrast erhöhen" (Kontur Weiß 40 Prozent), einheitliche Haptik pro Ereignis.

---

## 3. Alle neuen Features in Klartext, nach Wow-Faktor

Zwanzig, nur was im Code steht. Wow ist meine Schätzung aus dem Code, nicht gemessen.

1. **Coach-Anruf**: Vollbild-Gespräch mit Stumm, Untertiteln, Laufzeit, Auflegen, Dazwischenreden und Unterbrechen per Tipp.
2. **Coach-Orb**: lebende Glaskugel, die zuhört, denkt, spricht und reagiert; der Rand glüht in der heutigen Recovery-Farbe.
3. **Health-Age-Orb**: Partikelplanet mit Neige-Parallax, Lichtreflex und ruhiger Atmung; Farbe zeigt jünger oder älter.
4. **"Frag den Coach"-Pille** in der Tab-Leiste mit Zoom-Übergang und Halte-Menü mit allen zwölf Schnellaktionen (Ersatz für das Plus-Menü).
5. **Streaming-Antworten** Wort für Wort mit Stopp-Knopf, Anthropic mit OpenAI-Rückfall und lokaler Antwort als letztem Netz.
6. **Schnelleingabe im Coach**: "Wasser 500", "Gewicht 82,4", "Kaffee", "Timer 10 Minuten" als bestätigbare Karte.
7. **Jahre-Konto**: Was der heutige Tag am Health Age ändert, aufgeteilt nach Faktoren.
8. **Tagesfluss**: 24-Stunden-Band mit Schlaf, Training, Stressphasen, Mahlzeiten und Jetzt-Marke, jede Marke führt zum Detail.
9. **Beleg-Chip**: Unter jeder Coach-Antwort zeigt ein Tipp die Tageswerte, auf die sie sich stützt.
10. **Sternenhimmel** als Hintergrund aller Bildschirme: 56 Sterne, leichtes Funkeln, minimaler Parallax, abschaltbar.
11. **Food als Ringe und Mahlzeiten**: Kalorien-Budget als Ring mit geplantem Anteil, drei Makro-Ringe, Geisterzeilen für Geplantes, Fotokarten für fotografierte Mahlzeiten.
12. **Ein Erfassen-Feld** in Food (Text, Foto, Barcode) und Portionsregler mit Rast-Haptik.
13. **Schlafplan rechnet immer**: gemessen, geschätzt ("Basis") oder manuell ("Manuell"), mit eigenem Schlafbedarf in 15-Minuten-Schritten.
14. **Abend-Landebahn**: Letzte Mahlzeit, Wind-down, Licht aus als Zeiten rückwärts von der Bettzeit; der Abstand der letzten Mahlzeit lernt aus dem Food-Log.
15. **"Jetzt"-Streifen** auf Today: bis zu drei Aktionen aus Uhrzeit und Tageszustand.
16. **"Nur das Nächste"**: eine Aktion, "2 Min", Bettzeit-Band und eine verzeihende Belohnung.
17. **Recovery-Farben wählbar** (Klassisch, Farbenblind-freundlich, Einfarbig, Eigene mit Ablehnung zu ähnlicher Stufen); Strain-Farbe jetzt überall gleich, auch in Widgets.
18. **Einstellungen als Hierarchie** mit Suche, Live-Vorschau, einklappbaren Bereichen und gruppiertem 28-Designs-Raster.
19. **Atemfrequenz-Messung** auf der Brust (30 Sekunden vorher und nachher, Anzeige "14 → 9 Atemzüge pro Minute") in der Atemübung.
20. **Training-Held**: Muskelkarte der Routine, geschätzte Dauer, Erholungshinweis und "Lockere Einheit" bei roter Recovery.

Zusätzlich kleiner, aber real: Kopf-Kollaps im Health-Tab mit Mini-Kugel in der Leiste; sechs Vitalkapseln als Standard; getrennte Foto-Freigabe fürs Essen; einheitliche Haptik-Tabelle; Glasflächen mit Rückfall bei Barrierefreiheits-Einstellungen; Kontext-Chip im Coach.

### Im Konzept versprochen, im Code nicht vorhanden
- Eigenes Dock mit Logo als Today und Morph (Plan B gewählt, bewusst).
- Today-Karte "Als Nächstes" fürs Training; Training-Dock mit großen Rädchen; Rekord-Schimmer.
- `CoachAnswerCard` (Mini-Ring, Diagramm im Chat); Beleg mit Mini-Verlauf und 3-Tage-Experiment.
- Berührungsreaktion des Health-Orbs (Partikel weichen dem Finger aus).
- Coach-Einstellungen mit Anbieter, Gedächtnis, Stimme; "Food-Fotos als Hintergrundfarbe des Kopfscheins".
- Ziehen von Mahlzeiten zwischen Abschnitten; Rückgängig-Leiste nach dem Löschen.
- Gemeinsamer Bewegungsmanager (nur der Sternenhimmel nutzt `FormaTiltHub`, der Orb hat einen eigenen).

---

## 4. Top 7 Schwächen und Risiken

Reihenfolge nach Schaden für einen neuen Nutzer. "Nur iPhone" kennzeichnet, was ohne Gerät nicht entscheidbar ist.

1. **Training ist für einen Fremden nicht auffindbar.**
   Kein Reiter, keine Today-Karte, kein "Jetzt"-Chip. Sichtbar ist der Weg nur über Halten der Coach-Pille (Menü "Körper") oder Aktionstaste und Siri. Die Konzept-Karte "Als Nächstes" auf Today fehlt, und die Held-Karte im Training-Blatt kann nur öffnen, wer das Blatt kennt. Das Live-Training, eine Hauptfunktion, wird so zur Nebenfunktion. Behebung wäre klein (eine Today-Kachel oder ein Chip), aber sie fehlt.

2. **Nichts ist kompiliert, nichts auf dem iPhone gesehen, und die Hauptversprechen hängen an iOS-26-APIs.**
   `tabViewBottomAccessory` mit `tabViewBottomAccessoryPlacement`, `glassEffect`, `GlassEffectContainer`, Zoom-Übergang aus der Pille, `onScrollGeometryChange`, `@Entry`, Swift-6-Strenge in Audio-Rückrufen (`CoachDictation`), `MainActor.assumeIsolated` in Zeichenblöcken. Bei der Menge uncommitteter Änderungen (rund 90 Dateien betroffen) ist mindestens ein weiterer Build-Fehler wahrscheinlich. Nur iPhone: Aussehen der Pille bei eingeklappter Leiste, Glas bei echter Helligkeit, Zoom-Übergang.

3. **Der Anruf fühlt sich wahrscheinlich weniger lebendig an, als der Orb verspricht.**
   Die Stimme beginnt erst nach der vollständigen Antwort (kein Sprechen im Takt des Streams), die Systemstimme ist schlicht, Barge-in und Echo sind ungeprüft (Schwelle 0,5 über acht Bilder, Voice Processing mit vorab gelesenem Tap-Format), die Erkennung fällt ohne Gerätemodell still auf Apples Server zurück, was der Zustimmungsdialog und die Plan-Entscheidung nicht abdecken, und der Anruf endet beim Wechsel in den Hintergrund. Nur iPhone: Echo, Latenz, Stimmklang, Mikrofon-Handhabung.

4. **Dauerbewegung kostet Akku und Wärme.**
   Coach-Orb bis 60 Bilder/s mit Unschärfe und additivem Mischen und ohne Pause im Hintergrund oder Stromsparmodus; Health-Orb mit 3.200 Partikeln bei 30 Bildern/s; Sternenhimmel auf jedem Bildschirm bei 15 Bildern/s; zwei getrennte Bewegungsmanager. Das widerspricht dem eigenen Prinzip "nichts Dauerlaufendes" und dem Plan "ein gemeinsamer Manager". Nur iPhone: Wärme, Akku in einer Stunde Nutzung, Ruckeln auf älteren Geräten.

5. **Zu viele Funktionen liegen hinter versteckten Gesten.**
   Alle Schnellaktionen (Plus-Ersatz) hinter dem Halten der Pille; "Nur das Nächste" hinter dem Halten des Kopfs; Orb-Tipp im Coach startet einen Anruf (mit Mikrofon-Abfrage); Wasser entfernen nur im Halten-Menü; "Anpassen" per Hochziehen. Der Plan selbst nannte versteckte Gesten für ADHS schlecht. Ein Fremder entdeckt das meiste nur durch Zufall.

6. **Food bleibt auf halbem Weg und hat drei Stolpersteine.**
   Bildkarten nur für Foto-Einträge, sonst Listenzeilen; Foto-Karte zeigt nur den ersten Eintrag eines Tellers mit seiner kcal; der Foto-Weg endet bei fehlender Freigabe in einer Sackgasse ("Erlaube das zuerst im Coach") ohne Knopf; unten stapeln sich Erfassen-Feld, Coach-Pille und Tab-Leiste, drei Glasflächen. Nur iPhone: wie eng dieser Stapel wirkt, besonders auf kleinen iPhones.

7. **Ehrlichkeits- und Vertrauenslücken in Details.**
   Brustatmung: Schwelle 0,0005 g bei 20 Hz und nur 30 Sekunden; bei sehr langsamer Atmung (unter etwa 8 Atemzügen pro Minute) fehlen die drei Zyklen, dann steht "–". Ob Brustatmung auf dem Handy überhaupt zuverlässig lesbar ist, entscheidet nur ein Test auf der Brust. Jahre-Konto mit zwei Dezimalstellen und "Abend-Lernen" aus fünf Nächten wirken genauer, als sie sind. "Nur das Nächste" belohnt das Antippen, nicht das Erledigen. Außerdem laufen Coach-Schlüssel über `BundledKeys` aus dem App-Paket in den Schlüsselbund: in einer verteilten IPA sind sie auslesbar. Die App nennt sich in Texten "Health", das Projekt "Forma"; `TESTEN.md` beschreibt noch das alte Plus-Menü (T-21 bis T-24).

---

## 5. Noten (1 bis 10, aus dem Code gelesen)

| Dimension | Note | Begründung |
|---|---|---|
| Design | 8 | Die Bausteine (Orb, Glas mit Rückfällen, Tagesfluss, ruhige Zahlen, Farbrollen, einklappbare Bereiche) sind durchdacht und passen zum Konzept, aber ohne einen einzigen echten Screenshot bleibt es eine Lesung; Food ist noch eine Liste mit Ringen, und gestapeltes Glas unten ist ein offenes Risiko. |
| Intuition | 5 | Ruhige Oberfläche und klare Hauptflächen, aber Training ist nicht auffindbar, Schnellaktionen und "Nur das Nächste" liegen hinter Halte-Gesten, und der Orb-Tipp ruft per Zufall an. |
| Funktionsumfang | 9 | Sehr breit und tief für eine Ein-Personen-App (Coach mit Anruf und Streaming, Orb, Jahre-Konto, Schlafplan mit Stufen, Foto-Essen, Farbrollen, Widgets, Suche); abgezogen wird ein Punkt für die offenen Konzeptversprechen (Live-Training-Dock, Antwortkarten, Orb-Berührung). |

Gesamturteil: Ambitioniert, stimmig und funktionsstark, aber noch unbewiesen (nichts kompiliert, nichts auf dem iPhone gesehen); der größte Fehler für Fremde ist, dass Training im Alltag unsichtbar ist.

---

## Anhang: Empfohlene nächste Schritte (nur Hinweise, nichts umgesetzt)
1. Build per CI grün bekommen, bevor weiteres Design dazukommt; erst dann ein iPhone-Test mit Maxi.
2. Training auf Today sichtbar machen (eine Kachel oder ein "Jetzt"-Chip "Training starten"); danach die Held-Karte dorthin zeigen lassen.
3. `NextOnlyCard`: `done` erst setzen, wenn die Aktion wirklich gespeichert wurde.
4. Bildkarte nur zeigen, wenn die Foto-Aufnahme genau einen Eintrag erzeugt hat, oder die Summe aller Einträge der Aufnahme auf der Karte zeigen.
5. Foto-Freigabe in Food direkt anfragen statt auf den Coach zu verweisen.
6. Coach-Antwort schon während des Streams satzweise vorlesen; hochwertigere Systemstimme wählen; bei fehlender Geräte-Erkennung dem Nutzer sagen, dass Apple die Sprache verarbeitet.
7. Orb und Sternenhimmel bei Stromsparmodus und im Hintergrund pausieren; einen einzigen Bewegungsmanager für Orb und Sterne.
8. Name der App in allen Texten vereinheitlichen.
