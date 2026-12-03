# Hintergrund-Sync und Gratis-Apple-ID

**Stand:** Drei Wege, damit Daten da sind. Nichts davon lief auf einem Gerät.

## Was der Code tut
1. **Beim Öffnen:** `DataHub.refreshOnOpen()` (aus `FormaApp`, Szene aktiv) lädt Google neu, wenn der letzte Abruf von gestern ist oder die Morgengrenze (6 Uhr) überschritten wurde. HealthKit startet parallel. Bis dahin zeigt die App die gespeicherten Tageswerte.
2. **Hintergrundabruf:** `BackgroundRefresh.schedule()` meldet beim Wechsel in den Hintergrund einen `BGAppRefreshTask` an (`com.ma29xii.forma.refresh`, in `Info.plist` erlaubt, `UIBackgroundModes: fetch`). Morgens (5–11 Uhr) frühestens in 30 Minuten, sonst in höchstens 3 Stunden oder um 5:30. Der Handler plant zuerst den nächsten Termin, dann `backgroundHub.backgroundRefresh()`.
3. **Sichtbarkeit:** Einstellungen → Datenquellen zeigt den nächsten Termin, den letzten Versuch und den Fehlertext von iOS (`BackgroundRefresh.errorKey`).

## Grenzen (iOS, nicht Forma)
- iOS entscheidet, **ob und wann** es weckt. Es gibt keine Garantie und keinen festen Takt. Wer die App selten öffnet oder den Akku spart, wird seltener geweckt.
- **Silent Push** (Server weckt die App) gibt es nicht: Forma hat keinen Server und keine Push-Berechtigung. Das wäre mit kostenloser Apple-ID auch nicht möglich (kein APNs).
- Hintergrundaktualisierung muss in iOS für Forma an sein (Einstellungen → Allgemein → Hintergrundaktualisierung). Sonst steht dort der Fehlertext „… ist für Health aus".

## Kostenlose Apple-ID (Sideloadly)
1. `BGAppRefreshTask` und `fetch` brauchen **keine** Capability und gehen auch mit freier ID. Erwartet, aber ungeprüft.
2. **Profil läuft nach 7 Tagen ab:** Dann startet die App nicht, Hintergrundabruf stoppt. Neu signieren.
3. **Widgets:** Die App Group braucht ein Profil mit dieser Gruppe. Klappt sie nicht, bleiben Widgets leer; die App selbst läuft. Darum füllt `hasWidgetData` die Widgets auch ohne Google-Konto.
4. **Fallback ohne Weckruf:** Öffnen der App reicht (Punkt 1 oben); Pull-to-refresh in Health holt sofort.

Nicht geprüft: kein Gerätelauf, keine CI-Rückmeldung.

## Nachtrag: Auto-Sync (Stand 03.12.)
- **Nachtlauf:** `BGProcessingTask` `com.ma29xii.forma.process` (Info.plist: Kennung + `processing`), frühestens 2:30, nur mit Netz. Lädt Apple Health, dann Verlauf und Lücken (`backgroundProcessing`). Bricht bei Zeitablauf sauber ab (Expiration → Task abbrechen).
- **Backoff:** Fehlversuche in Folge (`partial`/`storageFailed`) verdoppeln die Wartezeit ab 15 Minuten, höchstens 6 Stunden; ein Erfolg setzt zurück (`BackgroundRefresh.record`).
- **Energiesparmodus:** frühestens in 4 Stunden; beim Öffnen gilt „veraltet“ dann nach 2 Stunden statt 30 Minuten.
- **Öffnen:** Abruf, wenn der letzte älter als 30 Minuten ist (oder Tageswechsel / 6 Uhr). Widgets laden nur bei Änderung neu (war schon so in `WidgetBridge.publish`).
- **HealthKit-Hintergrundzustellung:** nicht eingebaut (`enableBackgroundDelivery` braucht ein eigenes Entitlement, mit Gratis-ID unbelegt). Ersatz: Abgleich im Hintergrundabruf, im Nachtlauf und beim Öffnen.
- **Nicht geprüft:** nichts lief auf einem Gerät; iOS entscheidet, wann es weckt.
