#!/usr/bin/env bash
# Show the target's printf output, RTT (Linux twin of monitor.ps1).
# Usage: ./scripts/monitor.sh        SEGGER J-Link RTT Viewer (window)
#        ./scripts/monitor.sh -t     in this terminal; stop with Ctrl+C
# Without the SEGGER software it always uses OpenOCD, in this terminal.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$root/scripts/env.sh"
if ! command -v JLinkExe >/dev/null; then   # no SEGGER software: OpenOCD, in this terminal
    echo "RTT through OpenOCD, stop with Ctrl+C."
    exec "$root/scripts/rtt_openocd.sh"
fi
device=STM32F407VE speed=4000 port=19021
if [[ ${1:-} != -t ]]; then
    command -v JLinkRTTViewerExe >/dev/null || { echo "JLinkRTTViewerExe not found. Run ./scripts/setup_linux.sh." >&2; exit 1; }
    exec JLinkRTTViewerExe --autoconnect --device "$device" --interface SWD --connection usb --speed "$speed"
fi
command -v JLinkGDBServerCLExe >/dev/null || { echo "JLinkGDBServerCLExe not found. Run ./scripts/setup_linux.sh." >&2; exit 1; }
# Reuse a J-Link session that already serves RTT; otherwise start our own GDB
# server, which connects without halting or resetting the board.
if ! nc -z 127.0.0.1 "$port" 2>/dev/null; then
    JLinkGDBServerCLExe -device "$device" -if SWD -speed "$speed" -nogui -noir -nohalt -silent \
        -RTTTelnetPort "$port" >/dev/null 2>&1 &
    gdb=$!
    trap 'kill "$gdb" 2>/dev/null || true' EXIT
    for _ in {1..50}; do
        nc -z 127.0.0.1 "$port" 2>/dev/null && break
        kill -0 "$gdb" 2>/dev/null || { echo "J-Link GDB server stopped. J-Trace connected, board powered?" >&2; exit 1; }
        sleep 0.2
    done
fi
echo "RTT on localhost:$port, stop with Ctrl+C."
nc 127.0.0.1 "$port"
