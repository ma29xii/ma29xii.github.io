# 08 Test-Fehler, Lauf 46980027896 (Job screens)

## 1) Unit-Tests (Exit 65)
- Kein einzelner Testfall ist fehlgeschlagen: im Log gibt es keine Zeilen "Test Case ... failed" oder "error: -[". Der Schritt zeigt "TEST FAILED", weil das Test-Target nicht kompiliert.
- Einziger Fehler: FormaTests/FreeColorTests.swift:9:37: error: sending 'defaults' risks causing data races
  Code: `addTeardownBlock { defaults.removePersistentDomain(forName: name) }` in makeDefaults() (Swift-6-Concurrency). Erwartet/tatsächlich entfällt, es ist ein Compilerfehler.
- Der Unit-Schritt filtert nur "error: -[", deshalb fehlt die Compilerzeile in seinem Log. Sie steht im UI-Schritt.

## 2) UI-Rundgang-Ergebnis
- Der Schritt prüft nur UI_STATUS=65. Der Rundgang lief nie: "Testing cancelled because the build failed."
- Ursache ist derselbe Compilerfehler in FreeColorTests.swift:9 (das Test-Bundle FormaTests wird mit gebaut). Kein Fehler in FormaUITests.
- Folge: keine Screenshots, nur manifest.json.

## 3) Besitzer
- FreeColorTests (freie Farbwahl, ThemeOverrides): Today/Widgets, also Session farben.
- Fix-Idee (nicht angewendet): defaults nicht im Teardown-Closure fangen, sondern die Suite per `let suite = name` (String) im Closure neu öffnen oder `UserDefaults(suiteName:)` dort erzeugen; alternativ die Klasse/Methode @MainActor.

Nicht geprüft: Xcode-Ergebnisbündel (xcresult), nur das Actions-Log.
