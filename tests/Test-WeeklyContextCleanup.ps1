Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\Invoke-WeeklyContextCleanup.ps1'
. $scriptPath

$failures = 0
function Assert-Equal {
    param($Expected, $Actual, [string]$TestName)
    if ($Expected -ne $Actual) {
        Write-Error "FAIL [$TestName] in $PSCommandPath`: expected '$Expected', got '$Actual'"
        $script:failures++
    } else {
        Write-Host "PASS [$TestName]"
    }
}

# 1. ISO week formatting
$week = Get-IsoWeekKey -Date ([datetime]'2026-12-19')
Assert-Equal '2026-W51' $week 'Get-IsoWeekKey_2026_12_19'

# 2. Completion state checks
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("arqm-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
try {
    $statePath = Join-Path $tmpDir 'last-cleanup.json'
    Assert-Equal $false (Test-AlreadyCompletedThisWeek -StatePath $statePath -WeekKey '2026-W51') 'MissingStateReturnsFalse'

    '{"week":"2026-W51","exitCode":1}' | Set-Content -LiteralPath $statePath -Encoding UTF8
    Assert-Equal $false (Test-AlreadyCompletedThisWeek -StatePath $statePath -WeekKey '2026-W51') 'FailedRunReturnsFalse'

    '{"week":"2026-W50","exitCode":0}' | Set-Content -LiteralPath $statePath -Encoding UTF8
    Assert-Equal $false (Test-AlreadyCompletedThisWeek -StatePath $statePath -WeekKey '2026-W51') 'PreviousWeekReturnsFalse'

    '{"week":"2026-W51","exitCode":0}' | Set-Content -LiteralPath $statePath -Encoding UTF8
    Assert-Equal $true (Test-AlreadyCompletedThisWeek -StatePath $statePath -WeekKey '2026-W51') 'CurrentWeekSuccessReturnsTrue'

    # 3. CLI argument order: --print must immediately precede prompt (not --mode)
    $cliArgs = Get-CleanupAgyArgs -Model 'gemini-4-neon-medium' -Prompt 'test prompt'
    $printIdx = [array]::IndexOf($cliArgs, '--print')
    Assert-Equal ($cliArgs.Count - 2) $printIdx 'PrintFlagPrecedesPrompt'
    Assert-Equal 'test prompt' $cliArgs[$printIdx + 1] 'PromptFollowsPrintFlag'

    # 4. End-to-end DryRun with fresh state dir
    $dryDir = Join-Path $tmpDir 'dry'
    $raw = & pwsh -NoProfile -File $scriptPath -StateDir $dryDir -DryRun
    Assert-Equal 0 $LASTEXITCODE 'DryRunExitCode'
    $obj = $raw | ConvertFrom-Json
    Assert-Equal 'gemini-4-neon-medium' $obj.model 'DryRunDefaultModel'
    Assert-Equal $true $obj.wouldRun 'DryRunWouldRun'
} finally {
    Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures -gt 0) {
    exit 1
}
Write-Host 'All tests passed.'
