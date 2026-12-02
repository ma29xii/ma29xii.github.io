# Coach-Stand (Session forma-coach), 1. Dezember 2026

Angehalten bei 77 % im 5-Stunden-Fenster. Nichts kompiliert, nichts committet.

## Im Quellcode fertig
- Tab-Leiste: Today, Food, Health; Coach-Pille `dock.coach` als `tabViewBottomAccessory`, Zoom-Übergang, Kontextmenü mit allen Schnellaktionen. Plus-Menü und Plus-Reiter entfernt (`PlusMenu.swift` gelöscht, `QuickAction.swift` und `QuickActionFlow.swift` neu).
- Coach-Chat: `CoachChatModel`, `CoachReplySource`, `CoachStreamDecoder`, `CoachProviders+Stream` (Streaming Anthropic, Rückfall OpenAI), `CoachMarkdown`, `CoachBubbleViews`, `CoachComposer`, `CoachStartPanel`.
- Orb und Anruf: `CoachOrb`, `CoachOrbMotion`, `CoachCallState` (Protokoll `CoachCallEngine`), `CoachCallView`, `CoachVoiceSession`, `CoachDictation` (Pegel), `CoachSpeaker`.
- Schnelleingabe: `QuickEntry` (Wasser, Gewicht, Kaffee) mit `QuickEntryCard`; `NextActionStrip` auf Today (eine Zeile in `TodayView`).
- Tests: `CoachStreamingTests`, `CoachOrbTests`, `QuickEntryTests`, angepasst `PlusCoachTests`, `F6PlusTests`, `ScreenTour`. TESTEN.md T-84 bis T-92.

## Nachtrag (Welle 4 Feinschliff und 5A, im Quellcode)
Impuls pro Wort (`willSpeakRange`), Ring „reagiert“, Recovery-Rand, Voice Processing (`setVoiceProcessingEnabled`), Stille 0,8 s, Unterbrechung und Hintergrund beenden den Anruf mit Hinweis, Untertitel-Schalter, VoiceOver-Wert, `-orbState`. „Beleg“-Chip (`CoachEvidence`) und Mahlzeit-Karte („2 Eier und Toast“ öffnet die Tracker-Suche).

## Nachtrag 2
Barge-in (Mikrofon bleibt beim Sprechen an, Pegel über 0,5 für 8 Bilder stoppt die Stimme), Zustandsautomat `CoachCallMachine` mit Tests, Timer-Karte, Kontext-Chip. Welle 3 geprüft: keine Reste von Plus-Menü oder Coach-Reiter im Code.

## Noch offen
- `CoachAnswerCard`. Apple-API-Namen (Voice Processing, `willSpeakRange`, Unterbrechung) gegen die Online-Doku prüfen. Barge-in-Schwelle am iPhone abstimmen (Echo des Lautsprechers).

## Nicht geprüft
Alles Kompilieren (Swift 6 in Audio-Rückrufen), Pille bei eingeklappter Leiste, Zoom-Übergang, Kontextmenü an der Pille, Orb-Optik, Mikrofon und Sprache auf dem iPhone.

## Nachtrag 3: „Nur das Nächste“ (Logik und Karte fertig, Today-Anbindung offen)
`NextOnlyRules` und `NextOnlyCard` (Plus/NextOnlyCard.swift) mit Tests (`NextOnlyTests`). Verzeihende Serie gibt es schon: `GoalStreak.current(..., forgiving: true)`.

Schnittstelle für forma-farben (TodayView, 5 Zeilen):
1. Schalter `@AppStorage("forma.today.nextOnly")` (Bool), z. B. in „Anpassen“.
2. Ist er an: statt der Kacheln `NextOnlyCard(day: <NextActionRules.Day wie in NextActionStrip>, bedtime: <empfohlene Bettzeit oder nil>, streakDays: GoalStreak.current(endingAt: .now, history: ..., forgiving: true).days) { app.requestedAction = $0 }`.
3. `NextActionStrip` in diesem Modus weglassen.
4. Bettzeit kommt aus DataHub (`sleepPlan`); ohne Wert erscheint kein Band.
5. Ids: `next.action`, `next.bedtime`, `next.reward`.
