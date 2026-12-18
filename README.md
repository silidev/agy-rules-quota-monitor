# agy-rules-quota-monitor

## Motivation
Antigravity lädt globale Rules, Skill-Beschreibungen und MCP-Tools bei jedem Modell-Schritt mit. Dieses Projekt überwacht einmal pro Woche **komplett ohne KI- und Tokenverbrauch**, wie viel Prozent der gesamten Token-Nutzung der letzten 7 Tage auf diese Anweisungen entfallen – und schickt eine Windows-Benachrichtigung, sobald der Anteil über **20 %** steigt.

## Funktionsweise
- **Auswertung:** Das Skript file://L:/Dropbox/Prog/antigravity/agy-rules-quota-monitor/scripts/measure_rules_quota.py liest die lokalen `transcript.jsonl`-Logs der letzten 7 Tage und vergleicht sie mit der aktuellen Größe aller aktiven Rules, Skills und MCP-Tools.
- **Benachrichtigung:** Liegt der Anteil über 20 %, zeigt file://L:/Dropbox/Prog/antigravity/agy-rules-quota-monitor/scripts/Check-RulesQuota.ps1 eine BurntToast-Meldung an. Darunter bleibt es still.
- **Zeitplan:**
  - `AgyRulesQuotaMonitor` (0-Token-Check): jeden **Samstag um 09:00 Uhr** (mit Standby-Nachholung).
  - `AgyWeeklyContextCleanup` (automatisches Kontext-Aufräumen mit `gemini-4-neon-medium`): jeden **Samstag um 10:00 Uhr** (mit Standby-Nachholung + 3× Retry alle 10 Min.; kürzt/lagert Regeln selbstständig aus und committet).
- **Manueller Test:**
```powershell
pwsh -NoProfile -File "L:\Dropbox\Prog\antigravity\agy-rules-quota-monitor\scripts\Check-RulesQuota.ps1" -ForceNotify
pwsh -NoProfile -File "L:\Dropbox\Prog\antigravity\agy-rules-quota-monitor\scripts\Invoke-WeeklyContextCleanup.ps1" -DryRun
```

## In Testing
- Unit-Tests und erster Task-Lauf eingerichtet; wartet auf regulären Wochenbetrieb.
