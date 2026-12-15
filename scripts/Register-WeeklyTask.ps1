param(
    [string]$TaskName = 'AgyRulesQuotaMonitor'
)

$ErrorActionPreference = 'Stop'
$runner = Join-Path $PSScriptRoot 'Check-RulesQuota.ps1'

$action = New-ScheduledTaskAction -Execute 'pwsh.exe' `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$runner`""
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Saturday -At '09:00'
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description 'Weekly zero-token check of Antigravity rules/skills/MCP token share (>20% BurntToast alert).' `
    -Force | Out-Null

Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State
