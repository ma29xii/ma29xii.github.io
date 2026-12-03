# forma-schlaf Stand (ungebaut, nichts committet)

- Fertig: Lückenliste 1–5 (Körpersignale/Schlafschuld an + Migration, Schuld mit Altersbedarf und 5 Nächten, SleepScoreBreakdownCard, Nickerchen via NapStore/SleepNapCard, Coach-Schlüssel-Zeile + Illness-Schalter in SettingsCoachPage).
- Tests neu/angepasst: SleepDebtTests, F6SmartTilesTests, TodayFlowTests, NapStoreTests, FreeColorTests (Swift-6-Fix).
- Offen: CI-Build und Testlauf (nichts lokal geprüft); Owner von DataHub, RingDetailView, SettingsPages, TodayView/TodayTiles über meine kleinen Hook-ins informieren.
- Risiko: ScoreEngine.sleepDebtBase liest forma.birthYear aus UserDefaults.standard (Tests ohne Geburtsjahr rechnen mit 7,75 h).
