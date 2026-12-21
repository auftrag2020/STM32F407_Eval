# Flash the firmware with J-Link (J-Trace) over SWD, then reset and run.
# Usage: .\scripts\flash.ps1 [-Preset debug] [-Speed 4000]
param(
    [string]$Preset = "debug",
    [int]$Speed = 4000,
    [string]$Device = "STM32F407VE"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$hex = Join-Path $root "build\$Preset\stm32f407_blinky.hex"
if (-not (Test-Path $hex)) { throw "No firmware at $hex. Run: cmake --build --preset $Preset" }

$jlink = (Get-Command JLink.exe -ErrorAction SilentlyContinue).Source
if (-not $jlink) {
    $jlink = Get-ChildItem "C:\Program Files\SEGGER" -Recurse -Filter JLink.exe -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $jlink) { throw "JLink.exe not found. Install the SEGGER J-Link Software Pack." }

$script = Join-Path $env:TEMP "stm32f407_flash.jlink"
@"
r
h
loadfile "$hex"
r
g
qc
"@ | Set-Content -Encoding ascii $script

& $jlink -NoGui 1 -ExitOnError 1 -AutoConnect 1 -Device $Device -If SWD -Speed $Speed -CommandFile $script
if ($LASTEXITCODE -ne 0) { throw "J-Link flashing failed (exit $LASTEXITCODE)" }
