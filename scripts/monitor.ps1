# Serial monitor: shows the target's printf output (RTT) in a PuTTY window.
#
# Starts the J-Link GDB server in the background (it connects to the board
# through the J-Trace without halting or resetting it) and opens PuTTY on the
# server's RTT telnet port. Closing PuTTY stops the server again.
#
# Usage: .\scripts\monitor.ps1 [-Port 19021] [-Device STM32F407VE] [-Speed 4000]
param(
    [int]$Port = 19021,
    [string]$Device = "STM32F407VE",
    [int]$Speed = 4000,
    [switch]$Putty
)
$ErrorActionPreference = "Stop"

function Find-Exe([string]$name, [string[]]$dirs) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($d in $dirs) {
        $hit = Get-ChildItem (Join-Path $d $name) -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

# Default: SEGGER J-Link RTT Viewer, connecting straight over USB.
# Pass -Putty to use the PuTTY route below instead.
if (-not $Putty) {
    $viewer = Find-Exe "JLinkRTTViewer.exe" @("C:\Program Files\SEGGER\JLink*", "C:\Program Files (x86)\SEGGER\JLink*")
    if (-not $viewer) { throw "JLinkRTTViewer.exe not found. Install the SEGGER J-Link Software Pack." }
    Start-Process $viewer -ArgumentList "--autoconnect --device $Device --interface SWD --connection usb --speed $Speed"
    return
}

$gdbExe = Find-Exe "JLinkGDBServerCL.exe" @("C:\Program Files\SEGGER\JLink*", "C:\Program Files (x86)\SEGGER\JLink*")
if (-not $gdbExe) { throw "JLinkGDBServerCL.exe not found. Install the SEGGER J-Link Software Pack." }
$putty = Find-Exe "putty.exe" @("C:\Program Files\PuTTY", "C:\Program Files (x86)\PuTTY")
if (-not $putty) { throw "putty.exe not found. Install it with: winget install PuTTY.PuTTY" }

function Test-Port([int]$p) {
    [bool](Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue)
}

# Reuse a J-Link session that already serves RTT (an Ozone or GDB debug
# session does); otherwise start our own GDB server just for RTT.
$gdb = $null
if (-not (Test-Port $Port)) {
    $gdbArgs = "-device $Device -if SWD -speed $Speed -nogui -noir -nohalt -silent -RTTTelnetPort $Port"
    $gdb = Start-Process $gdbExe -ArgumentList $gdbArgs -PassThru -WindowStyle Hidden
    $deadline = (Get-Date).AddSeconds(10)
    while (-not (Test-Port $Port)) {
        if ($gdb.HasExited) { throw "J-Link GDB server stopped (exit $($gdb.ExitCode)). Is the J-Trace connected and the board powered?" }
        if ((Get-Date) -gt $deadline) { Stop-Process -Id $gdb.Id -Force; throw "RTT port $Port did not open." }
        Start-Sleep -Milliseconds 200
    }
}

Write-Host "RTT terminal on localhost:$Port. Close the PuTTY window to stop." -ForegroundColor Cyan
try {
    # Raw TCP: the target sends "\r\n" line ends, so no newline translation is needed.
    $p = Start-Process $putty -ArgumentList "-raw -P $Port 127.0.0.1" -PassThru
    $p.WaitForExit()
} finally {
    if ($gdb -and -not $gdb.HasExited) { Stop-Process -Id $gdb.Id -Force }
}
