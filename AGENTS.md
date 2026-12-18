# agy-rules-quota-monitor

- **Project abbreviation:** `ARQM`
- **Purpose:** Zero-token weekly check of Antigravity customization overhead (global rules + plugin skill frontmatter + MCP tool declarations) vs. total tokens across trailing 7 days in `transcript.jsonl`.
- **Key paths:**
  - Measurement script: `scripts/measure_rules_quota.py` (reads `~/.gemini/config/plugins`, `~/.gemini/config/plugins.json`, `~/.gemini/antigravity/mcp`, and `~/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl`).
  - Runner & toast: `scripts/Check-RulesQuota.ps1` (uses `BurntToast` 1.1.0; writes last report to `%LOCALAPPDATA%\agy-rules-quota-monitor\last-run.json`, never to Dropbox).
  - Scheduled Task (0-token monitor): `AgyRulesQuotaMonitor` (registered via `scripts/Register-WeeklyTask.ps1`, runs Saturdays 09:00 with `StartWhenAvailable`).
  - Weekly context cleanup: `scripts/Invoke-WeeklyContextCleanup.ps1` (runs `agy --print --mode auto --dangerously-skip-permissions --model gemini-4-neon-medium` directly to trim/offload context and commit; ISO-week duplicate guard in `%LOCALAPPDATA%\agy-rules-quota-monitor\last-cleanup.json`, log in `weekly-cleanup.log`, background BurntToast on success).
  - Scheduled Task (cleanup): `AgyWeeklyContextCleanup` (registered via `scripts/Register-WeeklyCleanupTask.ps1`, runs Saturdays 10:00 via `conhost.exe --headless pwsh.exe` with `StartWhenAvailable`, `RestartCount 3`, `RestartInterval 10m`).
  - Cleanup unit tests: `tests/Test-WeeklyContextCleanup.ps1`.
- **Estimation quirk:** Antigravity UI estimates customization tokens at ~3 chars/token; `measure_rules_quota.py` uses `round(chars / 3)` so it runs without external tokenizer dependencies.
- **Toast click quirk:** `New-BurntToastNotification` launches a `pwsh` console window on click; `Check-RulesQuota.ps1` uses `New-BTContent -ActivationType Background` + `Submit-BTNotification` so clicking the toast only dismisses it.
