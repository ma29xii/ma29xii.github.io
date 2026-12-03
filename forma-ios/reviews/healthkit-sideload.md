# HealthKit und Sideloadly (kostenlose Apple-ID)

**Stand:** Der Code liest HealthKit nur, wenn das Build es darf. `Forma.entitlements` enthält den Schlüssel bewusst **nicht**.

## Warum nicht einfach eintragen
- Eine kostenlose Apple-ID kann kein Profil mit `com.apple.developer.healthkit` bekommen. Steht der Schlüssel in den Entitlements, schlägt das Signieren mit Sideloadly fehl oder die App startet nicht. Dann wäre die ganze App weg, nicht nur HealthKit.
- Fehlt der Schlüssel, aber der Code fragt trotzdem an, wirft `requestAuthorization` eine Ausnahme und die App stürzt ab.

## Was der Code tut
- `HealthKitAccess.isEntitled` ist ohne Build-Bedingung `FORMA_HEALTHKIT` immer `false`; mit ihr prüft es das eingebettete Profil (`embedded.mobileprovision`) auf `com.apple.developer.healthkit`. Nur dann wird angefragt. Sonst: kein Aufruf, `[]`, die App läuft normal mit Google.
- TestFlight/App Store haben kein eingebettetes Profil und gelten als erlaubt.
- Abgelehnte Freigabe oder Abfragefehler stürzen nicht ab; Abfragefehler stehen als Hinweis in Einstellungen → Datenquellen (`hub.syncNote`).
- `Info.plist` hat `NSHealthShareUsageDescription`. Schreiben (`NSHealthUpdateUsageDescription`) braucht die App nicht.

## Was beim Sideloaden schiefgehen kann
1. **Kein HealthKit, still:** Mit kostenloser ID ist `isEntitled` false. Apple-Health-Werte (zweite Quelle, Gewicht) erscheinen nie. Das ist erwartet, kein Fehler.
2. **Entitlement trotzdem im Paket:** Wer `Forma.healthkit.entitlements` nutzt, bekommt mit kostenloser ID Signierfehler („entitlement not supported" / Profil ungültig).
3. **Profil läuft nach 7 Tagen ab:** Die App startet dann nicht mehr; neu signieren. Die App-Gruppe (Widgets) hat dieselbe Grenze.
4. **App-ID-Limit:** Kostenlose IDs haben wenige neue App-IDs pro Woche; Forma braucht zwei (App + Widgets).
5. **Falsche Erkennung:** Enthält das Profil das Wort `com.apple.developer.healthkit` aus anderem Grund, wird fälschlich angefragt. Unwahrscheinlich; ein Absturz wäre dann an `requestAuthorization` sichtbar.

## HealthKit wirklich einschalten (bezahltes Entwicklerkonto)
1. In `project.yml` bei `CODE_SIGN_ENTITLEMENTS` `Forma/Resources/Forma.healthkit.entitlements` eintragen und beim Forma-Target `SWIFT_ACTIVE_COMPILATION_CONDITIONS: FORMA_HEALTHKIT` setzen. Ohne diese Bedingung bleibt `HealthKitAccess.isEntitled` immer `false` (auch bei TestFlight, wo kein Profil zum Prüfen da ist).
2. Im Apple-Developer-Portal die App-ID `com.ma29xii.forma` um HealthKit erweitern, Profil neu erzeugen.
3. XcodeGen laufen lassen, bauen, auf einem echten iPhone prüfen (Simulator reicht für die Freigabe nicht).

Nicht geprüft: nichts davon lief auf einem Gerät.

6. **Oberfläche:** Einstellungen → Datenquellen hat einen eigenen Abschnitt „Apple Health“ (unabhängig von Google): Status, letzter Abgleich, Verbinden, Abgleichen, Trennen und ein Fehlerhinweis. Ohne Freischaltung steht dort „nicht freigeschaltet“ mit Verweis auf diese Datei; es wird nichts angefragt. Verbunden wird erst auf Tipp (vorher las die App beim Öffnen von selbst). „Trennen“ stoppt nur das Lesen in Forma; die iOS-Freigabe nimmst du in iOS → Einstellungen → Health → Datenzugriff zurück.
7. **Vorrang:** Abschnitt „Vorrang“ erscheint, sobald Apple Health verbunden ist: je Gruppe (Schlaf, Herz und Atmung, Aktivität und Training, Körper) Google oder Apple zuerst; die andere Quelle füllt Lücken.
8. **Hevy:** Hevy schreibt Trainings in Apple Health (laut Hevy-Funktion, nicht auf diesem Gerät geprüft). Sie kommen als Krafttraining. Training aus Apple und Google wird zusammengeführt; gleiche Zeit (Start und Ende je ±5 Minuten) zählt einmal, auch bei anderer Art. Gegen Forma-eigene Einheiten gilt die bestehende Dublettenprüfung (`isDuplicate`).
