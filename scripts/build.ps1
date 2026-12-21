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
Push-Location $root
try {
    if ($Rebuild -and (Test-Path "build\$Preset")) { Remove-Item -Recurse -Force "build\$Preset" }
    if (-not (Test-Path "build\$Preset\build.ninja")) {
        cmake --preset $Preset
        if ($LASTEXITCODE -ne 0) { throw "CMake configure failed" }
    }
    Write-Host ("{0} ({1})" -f $(if ($Rebuild) { "Full rebuild" } else { "Incremental build" }), $Preset) -ForegroundColor Cyan
    cmake --build --preset $Preset
    if ($LASTEXITCODE -ne 0) { throw "Build failed" }
    Write-Host "Built build\$Preset\stm32f407_blinky.hex" -ForegroundColor Green
} finally {
    Pop-Location
}

if ($Flash) { & (Join-Path $PSScriptRoot "flash.ps1") -Preset $Preset }
