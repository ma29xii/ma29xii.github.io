# Today und Widgets: Stand (forma-today)

Alles unten ist nur per Lesen geprüft, nichts gebaut, nichts committet. Code ist konsistent, nichts halb editiert.

- **Fertig:** Wisch-Paging zwischen Tagen mit Rücksprung-Chip (kein Tageswähler mehr), Titel „Today“ entfernt, alle `MetricScale` auf `Theme.strain`, Kacheln `.experiment` und `.weekPlan` eingehängt, `BreathNudge` und `NextOnlyCard` angeschlossen, Tests angepasst.
- **Widget-Varianten:** 15 Entwürfe in `Shared/WidgetDesign/`, Test `WidgetVariantSnapshotTests` rendert hell und dunkel. Workflow `forma-ios.yml` (Job `screens`) lädt sie als Artifact „Widget-Varianten“ hoch. Noch nicht an echte Daten angeschlossen.
- **Offen:** Detailseiten (`TodayRiverPage`, `TodayRingPage`) zeigen bei Vortagen noch heute; erst aus dem Snapshot füllen, wenn forma-healthage `DaySnapshot` lesbar macht.
- **Offen:** Widget-Variante nach Maxis Wahl verdrahten (AppIntent oder Einstellung); `DayModePicker` in die Einstellungen (forma-schlaf); Wisch-Geste gegen `DayRiver` auf dem iPhone prüfen.
