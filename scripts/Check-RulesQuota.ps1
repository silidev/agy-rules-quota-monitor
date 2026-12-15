param(
    [int]$Days = 7,
    [double]$ThresholdPct = 20.0,
    [switch]$ForceNotify
)

$ErrorActionPreference = 'Stop'
$pyScript = Join-Path $PSScriptRoot 'measure_rules_quota.py'
$raw = & python $pyScript --days $Days --threshold $ThresholdPct
if ($LASTEXITCODE -ne 0) {
    throw "measure_rules_quota.py failed with exit code $LASTEXITCODE"
}

$report = $raw | ConvertFrom-Json
$stateDir = Join-Path $env:LOCALAPPDATA 'agy-rules-quota-monitor'
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
$raw | Set-Content -Path (Join-Path $stateDir 'last-run.json') -Encoding UTF8

if ($report.exceeds_threshold -or $ForceNotify) {
    Import-Module BurntToast -ErrorAction Stop
    $title = "Antigravity Rules-Anteil: $($report.overhead_pct) %"
    $body = "Letzte $($report.days) Tage: $($report.overhead_per_step) Customizations-Tokens/Schritt " +
            "($($report.conversations) Chats, $($report.steps) Schritte, Cache $($report.cache_hit_pct) %)."
    $binding = New-BTBinding -Children (New-BTText -Text $title), (New-BTText -Text $body)
    $visual = New-BTVisual -BindingGeneric $binding
    $content = New-BTContent -Visual $visual -ActivationType Background
    Submit-BTNotification -Content $content
}

$report | ConvertTo-Json -Compress
