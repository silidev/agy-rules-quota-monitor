param(
    [string]$TaskName = 'AgyRulesQuotaMonitor'
)

$ErrorActionPreference = 'Stop'
$runner = Join-Path $PSScriptRoot 'Check-RulesQuota.ps1'

$pwsh = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\pwsh.exe'
if (-not (Test-Path $pwsh)) {
    $pwsh = (Get-Command pwsh.exe -ErrorAction Stop).Source
}

$action = New-ScheduledTaskAction -Execute 'C:\Windows\System32\conhost.exe' `
    -Argument "--headless `"$pwsh`" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$runner`""
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Saturday -At '09:00'
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description 'Weekly zero-token check of Antigravity rules/skills/MCP token share (>20% BurntToast alert).' `
    -Force | Out-Null

Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State
