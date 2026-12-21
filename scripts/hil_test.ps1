# HIL gate: flash the board, capture its RTT output, and check it against a
# spec's machine-readable acceptance checks. Exit code 0 = PASS, 1 = FAIL,
# 2 = setup error (no probe, no firmware, bad check file).
#
# Usage:
#   .\scripts\hil_test.ps1 -Spec specs\SPEC-001-blink-100ms.hil.json
#   .\scripts\hil_test.ps1 -Spec <file> -NoFlash      # test what is already on the board
#   .\scripts\hil_test.ps1 -Spec <file> -Build        # incremental build first
#   .\scripts\hil_test.ps1 -Spec <file> -RttFile <capture.txt>   # re-check a saved capture, no hardware
#
# Check file format (JSON), see specs/_TEMPLATE.hil.json:
# {
#   "capture_s": 6,                         seconds of RTT to record
#   "checks": [
#     { "name": "...", "type": "contains", "pattern": "<regex>" },
#     { "name": "...", "type": "absent",   "pattern": "<regex>" },
#     { "name": "...", "type": "count",    "pattern": "<regex>", "min": 10, "max": 100 },
#     { "name": "...", "type": "period",   "pattern": "<regex with (?<n>\\d+) and (?<t>\\d+)>",
#       "expected_ms": 100, "tolerance_ms": 1, "min_samples": 20 },
#     { "name": "...", "type": "max",      "pattern": "<regex with (?<v>\\d+)>", "max": 0 }
#   ]
# }
#   contains  at least one line matches
#   absent    no line matches (e.g. ASSERT, HardFault)
#   count     number of matching lines is within [min, max]
#   period    for consecutive samples n and n+1, (t[n+1] - t[n]) must be
#             expected_ms +- tolerance_ms; samples with a gap in n are skipped
#   max       every captured value v is <= max (e.g. overrun counters)
param(
    [Parameter(Mandatory = $true)][string]$Spec,
    [switch]$NoFlash,
    [switch]$Build,
    [string]$RttFile,
    [string]$Preset = "debug",
    [string]$Device = "STM32F407VE",
    [int]$Speed = 4000
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

function Exit-Setup([string]$msg) { Write-Host "HIL SETUP ERROR: $msg" -ForegroundColor Red; exit 2 }

if (-not (Test-Path $Spec)) { Exit-Setup "check file not found: $Spec" }
try { $cfg = Get-Content $Spec -Raw | ConvertFrom-Json } catch { Exit-Setup "cannot parse $Spec as JSON: $_" }
if (-not $cfg.checks) { Exit-Setup "$Spec has no 'checks'" }
$captureS = if ($cfg.capture_s) { [int]$cfg.capture_s } else { 5 }

$name = [IO.Path]::GetFileNameWithoutExtension($Spec) -replace '\.hil$', ''
$outDir = Join-Path $root "build\hil"
New-Item -ItemType Directory -Force $outDir | Out-Null

if ($RttFile) {
    if (-not (Test-Path $RttFile)) { Exit-Setup "capture not found: $RttFile" }
    $rttFile = (Resolve-Path $RttFile).Path
    Write-Host "Offline: checking saved capture $RttFile (no build, flash or capture)"
} else {
# Probe present? (SEGGER USB vendor ID 1366)
if (-not (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_1366' })) {
    Exit-Setup "no J-Link/J-Trace on USB. Plug in the probe and power the board."
}

$logger = Get-ChildItem "C:\Program Files\SEGGER\JLink*\JLinkRTTLogger.exe" -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $logger) { Exit-Setup "JLinkRTTLogger.exe not found (SEGGER J-Link Software Pack)" }

# 1. Build / flash
# Child scripts write to stderr on failure; don't let that throw here.
$ErrorActionPreference = "Continue"
if ($Build) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build.ps1") -i -Preset $Preset
    if ($LASTEXITCODE -ne 0) { Exit-Setup "build failed" }
}
if (-not $NoFlash) {
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "flash.ps1") -Preset $Preset 2>&1
    if ($LASTEXITCODE -ne 0) { $out | Select-Object -Last 15 | Write-Host; Exit-Setup "flash failed" }
    Write-Host "Flashed build\$Preset\stm32f407_blinky.hex"
}

$ErrorActionPreference = "Stop"

# 2. Capture RTT
$rttFile = Join-Path $outDir "$name.rtt.txt"
Remove-Item $rttFile -ErrorAction SilentlyContinue
$p = Start-Process $logger -ArgumentList "-Device $Device -If SWD -Speed $Speed -RTTChannel 0 `"$rttFile`"" -PassThru -WindowStyle Hidden
Start-Sleep -Seconds $captureS
if ($p.HasExited) { Exit-Setup "JLinkRTTLogger exited early (exit $($p.ExitCode)). Probe connected, board powered?" }
Stop-Process -Id $p.Id -Force
Start-Sleep -Milliseconds 300
if (-not (Test-Path $rttFile)) { Exit-Setup "no RTT capture written" }
}
$lines = @(Get-Content $rttFile | ForEach-Object { $_.TrimEnd() } | Where-Object { $_ })
if ($RttFile) { Write-Host "Read $($lines.Count) RTT lines from $RttFile" } else { Write-Host "Captured $($lines.Count) RTT lines in $captureS s -> build\hil\$name.rtt.txt" }

# 3. Evaluate checks
$results = @()
foreach ($c in $cfg.checks) {
    $re = [regex]$c.pattern
    $hits = @($lines | Where-Object { $re.IsMatch($_) })
    $ok = $false; $detail = ""
    switch ($c.type) {
        "contains" { $ok = $hits.Count -gt 0; $detail = "$($hits.Count) matching lines" }
        "absent"   { $ok = $hits.Count -eq 0; $detail = if ($ok) { "none" } else { "first: $($hits[0])" } }
        "count" {
            $min = if ($null -ne $c.min) { [int]$c.min } else { 0 }
            $max = if ($null -ne $c.max) { [int]$c.max } else { [int]::MaxValue }
            $ok = $hits.Count -ge $min -and $hits.Count -le $max
            $detail = if ($max -eq [int]::MaxValue) { "$($hits.Count) lines (need >= $min)" } else { "$($hits.Count) lines (allowed $min..$max)" }
        }
        "period" {
            $samples = foreach ($h in $hits) { $m = $re.Match($h); [pscustomobject]@{ n = [long]$m.Groups['n'].Value; t = [long]$m.Groups['t'].Value } }
            $deltas = @()
            for ($i = 1; $i -lt @($samples).Count; $i++) {
                if ($samples[$i].n -eq $samples[$i - 1].n + 1) { $deltas += $samples[$i].t - $samples[$i - 1].t }
            }
            $exp = [double]$c.expected_ms; $tol = [double]$c.tolerance_ms
            $minS = if ($c.min_samples) { [int]$c.min_samples } else { 5 }
            $bad = @($deltas | Where-Object { [math]::Abs($_ - $exp) -gt $tol })
            $ok = $deltas.Count -ge $minS -and $bad.Count -eq 0
            if ($deltas.Count) {
                $st = $deltas | Measure-Object -Minimum -Maximum -Average
                $detail = "{0} periods, min {1} / avg {2:0.0} / max {3} ms (want {4} +- {5})" -f $deltas.Count, $st.Minimum, $st.Average, $st.Maximum, $exp, $tol
            } else { $detail = "no consecutive samples" }
            if ($deltas.Count -lt $minS) { $detail += ", need >= $minS samples" }
        }
        "max" {
            $vals = @($hits | ForEach-Object { [long]$re.Match($_).Groups['v'].Value })
            $ok = $vals.Count -gt 0 -and -not ($vals | Where-Object { $_ -gt [long]$c.max })
            $detail = if ($vals.Count) { "max seen $(($vals | Measure-Object -Maximum).Maximum) (limit $($c.max))" } else { "no values captured" }
        }
        default { Exit-Setup "unknown check type '$($c.type)' in $Spec" }
    }
    $results += [pscustomobject]@{ Result = $(if ($ok) { "PASS" } else { "FAIL" }); Check = $c.name; Detail = $detail }
}

$report = Join-Path $outDir "$name.report.txt"
$results | Format-Table -AutoSize -Wrap | Out-String -Width 200 | Set-Content $report
foreach ($r in $results) {
    $color = if ($r.Result -eq "PASS") { "Green" } else { "Red" }
    Write-Host ("[{0}] {1}: {2}" -f $r.Result, $r.Check, $r.Detail) -ForegroundColor $color
}
$failed = @($results | Where-Object Result -eq "FAIL").Count
if ($failed) { Write-Host "HIL FAIL: $failed of $($results.Count) checks failed ($Spec)" -ForegroundColor Red; exit 1 }
Write-Host "HIL PASS: all $($results.Count) checks passed ($Spec)" -ForegroundColor Green
exit 0
