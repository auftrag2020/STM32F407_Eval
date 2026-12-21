# Build the firmware with Arm GCC + CMake + Ninja.
# Usage: .\scripts\build.ps1 [-i | -r] [-f] [-Preset debug|release]
#   -i  incremental build: recompile only what changed (default)
#   -r  rebuild: delete the build folder and compile everything
#   -f  flash the board after a successful build
param(
    [Alias("i")][switch]$Incremental,
    [Alias("r", "Clean")][switch]$Rebuild,
    [Alias("f")][switch]$Flash,
    [string]$Preset = "debug"
)
if ($Incremental -and $Rebuild) { throw "Use either -i (incremental) or -r (rebuild), not both." }
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

$vsCMake = "C:\Program Files*\Microsoft Visual Studio\*\*\Common7\IDE\CommonExtensions\Microsoft\CMake"
$tools = @(
    @{ exe = "arm-none-eabi-gcc.exe"; globs = @("C:\Program Files*\Arm GNU Toolchain arm-none-eabi\*\bin", "C:\ST\STM32CubeCLT*\GNU-tools-for-STM32\bin") },
    @{ exe = "cmake.exe"; globs = @("C:\Program Files\CMake\bin", "$vsCMake\CMake\bin") },
    @{ exe = "ninja.exe"; globs = @("$vsCMake\Ninja") }
)
# Add the tools to PATH for this run only, if they aren't there already.
foreach ($t in $tools) {
    if (Get-Command $t.exe -ErrorAction SilentlyContinue) { continue }
    $hit = $t.globs | ForEach-Object { Get-ChildItem (Join-Path $_ $t.exe) -ErrorAction SilentlyContinue } |
        Sort-Object FullName -Descending | Select-Object -First 1
    if (-not $hit) { throw "$($t.exe) not found. See README.md > Tools." }
    $env:PATH = "$($hit.DirectoryName);$env:PATH"
}

# Turns the build output into
#   [1/7] [OK] Building C object CMakeFiles/.../src/Led/Led.c.obj
#   [2/7] [WARNING] Building C object ...      followed by yellow WARNING: lines
#   [3/7] [ERROR] Building C object ...        followed by red ERROR: lines
# The [OK]/[WARNING]/[ERROR] tag comes from cmake/build_report.cmake, which
# prints it right after Ninja's "[n/N] ..." line for the same step.
function Format-BuildLine {
    begin {
        $rootFwd = ($root -replace '\\', '/').TrimEnd('/') + '/'
        $pending = $null     # Ninja status line waiting for its tag
        $block = $null       # OK / WARNING / ERROR of the current step
        $isLink = $false
        $skipCommand = $false
        $pendingParts = $null
        $tagColor = @{ OK = "Green"; WARNING = "Yellow"; ERROR = "Red" }
    }
    process {
        $line = "$_"
        $line = $line.Replace($rootFwd, "")
        if ($skipCommand) { $skipCommand = $false; return }   # command echoed after FAILED:

        if ($line -match '^(\[\d+/\d+\]) (.*)$') {
            if ($pending) { Write-Host $pending; $pending = $null }
            $pending = $line
            $pendingParts = $Matches[1], $Matches[2]
            $block = $null
            $isLink = $Matches[2] -like "Linking*"
            return
        }
        if ($line -match '^FAILED: ') { $skipCommand = $true; return }

        # Nothing changed since the last build: say so, and when that build was.
        if ($line -eq 'ninja: no work to do.') {
            $elf = Get-ChildItem "build\$Preset\*.elf" -ErrorAction SilentlyContinue | Select-Object -First 1
            $when = if ($elf) { " (last built $($elf.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')))" } else { "" }
            Write-Host "[OK] " -NoNewline -ForegroundColor Green
            Write-Host "Up to date: no source changed since the last build$when. Use -r to rebuild all."
            return
        }

        if ($line -match '^\[(OK|WARNING|ERROR)\] ' -and $pending) {
            $block = $Matches[1]
            $counter, $desc = $pendingParts
            Write-Host "$counter " -NoNewline
            Write-Host "[$block]" -NoNewline -ForegroundColor $tagColor[$block]
            Write-Host " $desc"
            $pending = $null
            return
        }
        if ($pending) { Write-Host $pending; $pending = $null }

        # Linker memory table and size output: print as is.
        if ($line -match '^\s*(Memory region|\S+:\s+\d+(\.\d+)? [KMG]?B\b)' -or
            $line -match '^\s*text\s+data\s+bss' -or $line -match '^\s*\d+\s+\d+\s+\d+\s+\d+\s+[0-9a-f]+\s') {
            Write-Host $line
        }
        # GCC diagnostic: file:line:col: warning|error|note: message
        elseif ($line -match '^(?<loc>.+?): (?<kind>fatal error|error|warning|note): (?<msg>.*)$') {
            switch ($Matches.kind) {
                "warning" { Write-Host "WARNING: $($Matches.loc): $($Matches.msg)" -ForegroundColor Yellow }
                "note"    { Write-Host "   note: $($Matches.loc): $($Matches.msg)" -ForegroundColor DarkGray }
                default   { Write-Host "ERROR: $($Matches.loc): $($Matches.msg)" -ForegroundColor Red }
            }
        }
        elseif ($line -match '^ninja: build stopped') {
            Write-Host $line -ForegroundColor Red
        }
        # Linker messages: strip the long ld.exe path.
        elseif ($isLink -and $block -eq "ERROR" -and $line.Trim()) {
            $msg = $line -replace '^.*?ld(\.exe)?: ', '' -replace '^collect2(\.exe)?: (error: )?', ''
            Write-Host "ERROR: $msg" -ForegroundColor Red
        }
        # Source excerpts, "In function ...", CMake/Ninja chatter.
        elseif ($block) {
            Write-Host "         $line" -ForegroundColor DarkGray
        }
        else {
            Write-Host $line
        }
    }
    end { if ($pending) { Write-Host $pending } }
}

Push-Location $root
$timer = [System.Diagnostics.Stopwatch]::StartNew()   # clean + configure + build
$failure = $null   # set to a message when configure or build fails
try {
    if ($Rebuild -and (Test-Path "build\$Preset")) { Remove-Item -Recurse -Force "build\$Preset" }
    # Configure every time (~0.1 s once cached): this re-scans src/ for added or
    # moved files. Its output is shown only if it fails.
    $configLog = cmd /c "cmake --preset $Preset 2>&1"
    if ($LASTEXITCODE -ne 0) { $configLog | Write-Host; $failure = "CMake configure failed"; return }
    Write-Host ("{0} ({1})" -f $(if ($Rebuild) { "Full rebuild" } else { "Incremental build" }), $Preset) -ForegroundColor Cyan
    # Run the build through cmd so stderr merges into stdout without PowerShell
    # turning it into error records, and format it line by line.
    cmd /c "cmake --build --preset $Preset 2>&1" | Format-BuildLine
    if ($LASTEXITCODE -ne 0) { $failure = "Build failed"; return }
    Write-Host "Built build\$Preset\stm32f407_blinky.hex" -ForegroundColor Green
} finally {
    $timer.Stop()
    $secs = $timer.Elapsed.TotalSeconds.ToString("0.00", [Globalization.CultureInfo]::InvariantCulture)
    Write-Host "Total build time: $secs s" -ForegroundColor Cyan
    Pop-Location
    # One red line instead of a PowerShell exception trace; exit code 1 for callers.
    if ($failure) { Write-Host $failure -ForegroundColor Red; exit 1 }
}

if ($Flash) { & (Join-Path $PSScriptRoot "flash.ps1") -Preset $Preset }
