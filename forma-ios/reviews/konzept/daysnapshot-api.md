# DaySnapshot-API (Entwurf, forma-healthage)

## Stufe 1 (steht, ungebaut)
- `SnapshotDayImages(hub:)` in `Data/SnapshotDayImages.swift` erfüllt `DayImageSource` (`metrics(on:)`, `oldest`).
- Quelle: `DataHub.imageDays` = Archiv (alle älteren Tage, Historien-Import) + gespeicherte letzte Monate, mit Forma-Trainings.
- Tausch in Today: `HubDayImages(days: hub.days)` → `SnapshotDayImages(hub: hub)`. Wegen `@MainActor`-init nur im View-Body aufrufen.
- Enthält Kennzahlen der Google-Reihen (Schlaf, HRV, Ruhepuls, Schritte, Training …). Scores werden wie heute aus den Tageswerten berechnet.

## Stufe 2 (offen)
- Pro abgeschlossenem Tag ein `DaySnapshot` (Codable) mit Kennzahlen, Scores, Essen, Training, Notizen, Modus; Ablage als eine Datei je Monat in Application Support.
- `SnapshotDayImages` liest dann zuerst den Snapshot, sonst `imageDays`. Schnittstelle für Today bleibt gleich.

## Stufe 2a (steht, ungebaut)
- `DaySnapshotStore` (`Data/DaySnapshotStore.swift`): friert Schlaf-, Recovery- und Strain-Score je Tag ein, sobald der Tag mindestens zwei Tage zurückliegt (späte Nachlieferungen vom Vortag zählen noch). Datei `day-snapshots.json` in Application Support.
- Lesen: `hub.snapshot(on: day) -> DaySnapshot?` (@MainActor). Essen, Notizen und Modus folgen mit Stufe 2b.
