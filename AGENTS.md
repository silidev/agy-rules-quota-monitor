# agy-rules-quota-monitor

- **Project abbreviation:** `ARQM`
- **Purpose:** Zero-token weekly check of Antigravity customization overhead (global rules + plugin skill frontmatter + MCP tool declarations) vs. total tokens across trailing 7 days in `transcript.jsonl`.
- **Key paths:**
  - Measurement script: `scripts/measure_rules_quota.py` (reads `~/.gemini/config/plugins`, `~/.gemini/config/plugins.json`, `~/.gemini/antigravity/mcp`, and `~/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl`).
  - Runner & toast: `scripts/Check-RulesQuota.ps1` (uses `BurntToast` 1.1.0; writes last report to `%LOCALAPPDATA%\agy-rules-quota-monitor\last-run.json`, never to Dropbox).
  - Scheduled Task: `AgyRulesQuotaMonitor` (registered via `scripts/Register-WeeklyTask.ps1`, runs Saturdays 09:00 with `StartWhenAvailable`).
- **Estimation quirk:** Antigravity UI estimates customization tokens at ~3 chars/token; `measure_rules_quota.py` uses `round(chars / 3)` so it runs without external tokenizer dependencies.
- **Toast click quirk:** `New-BurntToastNotification` launches a `pwsh` console window on click; `Check-RulesQuota.ps1` uses `New-BTContent -ActivationType Background` + `Submit-BTNotification` so clicking the toast only dismisses it.
