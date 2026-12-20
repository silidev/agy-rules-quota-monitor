# agy-rules-quota-monitor

## Motivation
Google Antigravity loads global rules, skill descriptions, and MCP tool declarations on every model step. Over time those instructions silently eat up a large share of your weekly quota. **agy-rules-quota-monitor** checks once a week—with **zero AI/token cost**—what percentage of your trailing 7-day token usage went into customizations, and sends a Windows toast notification when it crosses **20%**.

## How It Works
- **Measurement:** `scripts/measure_rules_quota.py` reads local `transcript.jsonl` logs from the last 7 days and compares total token usage against the estimated size of all active rules, skills, and MCP tools.
- **Notification:** If the share exceeds 20%, `scripts/Check-RulesQuota.ps1` displays a `BurntToast` notification. Below the threshold it stays quiet.
- **Schedules:**
  - `AgyRulesQuotaMonitor` (zero-token check): registered via `scripts/Register-WeeklyTask.ps1` (Saturdays at 09:00, with standby catch-up).
  - `AgyWeeklyContextCleanup` (optional automated cleanup via `agy`): registered via `scripts/Register-WeeklyCleanupTask.ps1` (Saturdays at 10:00, with standby catch-up and retries).

## Manual Test
```powershell
pwsh -NoProfile -File ".\scripts\Check-RulesQuota.ps1" -ForceNotify
pwsh -NoProfile -File ".\scripts\Invoke-WeeklyContextCleanup.ps1" -DryRun
```

## Tested On
- Windows 10 Pro (64-bit)
- PowerShell 7 (`pwsh`) with `BurntToast` 1.1.0
- Python 3.11

## More Antigravity Tools
- Web catalog: [silidev.github.io/#antigravity](https://silidev.github.io/#antigravity)
- Curated index: [github.com/silidev/agyTools](https://github.com/silidev/agyTools)
