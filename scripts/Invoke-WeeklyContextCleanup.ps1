param(
    [string]$Model = 'gemini-4-neon-medium',
    [string]$AgyPath = (Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'),
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'agy-rules-quota-monitor'),
    [switch]$Force,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-IsoWeekKey {
    param([datetime]$Date = (Get-Date))
    $year = [System.Globalization.ISOWeek]::GetYear($Date)
    $week = [System.Globalization.ISOWeek]::GetWeekOfYear($Date)
    return ('{0}-W{1:D2}' -f $year, $week)
}

function Test-AlreadyCompletedThisWeek {
    param(
        [string]$StatePath,
        [string]$WeekKey
    )
    if (-not (Test-Path -LiteralPath $StatePath)) {
        return $false
    }
    try {
        $state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
        return ($state.week -eq $WeekKey -and [int]$state.exitCode -eq 0)
    } catch {
        return $false
    }
}

function Write-CleanupLog {
    param(
        [string]$LogPath,
        [string]$Message,
        [int]$MaxLines = 200
    )
    $stamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    $line = "[$stamp] $Message"
    Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    if ($lines.Count -gt $MaxLines) {
        $lines | Select-Object -Last $MaxLines | Set-Content -LiteralPath $LogPath -Encoding UTF8
    }
}

function Get-CleanupPrompt {
    param([string]$MeasureScriptPath)
    return @"
Weekly Antigravity fresh-conversation context cleanup (automated run):
1. Measure current customization token overhead by running:
   python "$MeasureScriptPath" --days 7
2. Inspect always-loaded context for fresh conversations:
   - GMD main rules: C:\Users\helge\.gemini\config\plugins\GMD - Global Agents-md\rules\AGENTS.md
   - Other active plugin rules listed in C:\Users\helge\.gemini\config\plugins.json
   - Active skill frontmatter descriptions and MCP tool declarations
3. Identify concrete, high-value ways to shorten/deduplicate always-loaded rules or offload mechanical checks into zero-token hooks/scripts.
4. Before editing GMD, read the gmd-maintenance skill (and coding-standards if changing scripts/hooks). Preserve fixed rule IDs, rule nuances, and existing behavior.
5. If worthwhile token savings exist: apply the edits directly, run all relevant unit tests (e.g. node --test on GMD hook tests), and commit cleanly using Conventional Commits (push if a remote is configured). If everything is already lean and no worthwhile cuts exist, make no edits and finish briefly.
6. End with a concise German summary (before/after token delta and commits, if any).
"@
}

function Send-CleanupToast {
    param([string]$Title, [string]$Body)
    try {
        Import-Module BurntToast -ErrorAction Stop
        $binding = New-BTBinding -Children (New-BTText -Text $Title), (New-BTText -Text $Body)
        $visual = New-BTVisual -BindingGeneric $binding
        $content = New-BTContent -Visual $visual -ActivationType Background
        Submit-BTNotification -Content $content
    } catch {
        # Best-effort notification only.
    }
}

if ($MyInvocation.InvocationName -eq '.') {
    return
}

New-Item -ItemType Directory -Force -Path $StateDir | Out-Null
$statePath = Join-Path $StateDir 'last-cleanup.json'
$logPath = Join-Path $StateDir 'weekly-cleanup.log'
$weekKey = Get-IsoWeekKey

if (-not $Force -and (Test-AlreadyCompletedThisWeek -StatePath $statePath -WeekKey $weekKey)) {
    Write-CleanupLog -LogPath $logPath -Message "Skip: already completed for $weekKey."
    exit 0
}

$gmdDir = 'C:\Users\helge\.gemini\config\plugins\GMD - Global Agents-md'
$measureScript = Join-Path $PSScriptRoot 'measure_rules_quota.py'
if (-not (Test-Path -LiteralPath 'L:\ObsSync\o1\agyNotes') -or -not (Test-Path -LiteralPath $gmdDir) -or -not (Test-Path -LiteralPath $measureScript)) {
    Write-CleanupLog -LogPath $logPath -Message "Defer ($weekKey): required paths not yet available (L: or GMD missing)."
    exit 1
}

if (-not (Test-Path -LiteralPath $AgyPath)) {
    Write-CleanupLog -LogPath $logPath -Message "Error ($weekKey): agy binary not found at $AgyPath."
    exit 1
}

$prompt = Get-CleanupPrompt -MeasureScriptPath $measureScript
if ($DryRun) {
    [pscustomobject]@{
        week      = $weekKey
        model     = $Model
        agyPath   = $AgyPath
        statePath = $statePath
        wouldRun  = $true
    } | ConvertTo-Json -Compress
    exit 0
}

Write-CleanupLog -LogPath $logPath -Message "Starting weekly context cleanup ($weekKey, model=$Model)."
$output = & $AgyPath --print --mode auto --dangerously-skip-permissions --model $Model $prompt 2>&1
$exitCode = $LASTEXITCODE

if ($exitCode -eq 0) {
    $payload = [ordered]@{
        week        = $weekKey
        completedAt = (Get-Date).ToString('o')
        model       = $Model
        exitCode    = 0
    } | ConvertTo-Json
    Set-Content -LiteralPath $statePath -Value $payload -Encoding UTF8
    Write-CleanupLog -LogPath $logPath -Message "Completed weekly context cleanup ($weekKey, exit=0)."
    Send-CleanupToast -Title 'Kontext-Aufräumen abgeschlossen' -Body "Wöchentlicher Lauf ($weekKey, $Model) erfolgreich beendet."
    exit 0
}

$snippet = (($output | Select-Object -First 5) -join ' | ')
Write-CleanupLog -LogPath $logPath -Message "Failed weekly context cleanup ($weekKey, exit=$exitCode): $snippet"
exit $exitCode
