#!/usr/bin/env bash
# HIL gate (Linux twin of hil_test.ps1): flash the board, capture its RTT output and
# check it against a spec's .hil.json. Exit code 0 = PASS, 1 = FAIL, 2 = setup error.
# The check file format is described in hil_test.ps1; hil_check.py evaluates it.
# Usage: ./scripts/hil_test.sh -s specs/<spec>.hil.json [-b] [-n] [-p debug|release] [-r capture.txt]
#   -b  incremental build first
#   -n  no flash: test what is already on the board
#   -r  re-check a saved capture, no hardware
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
setup_error() { echo "HIL SETUP ERROR: $1" >&2; exit 2; }
spec='' build=0 noflash=0 preset=debug rtt='' device=STM32F407VE speed=4000
while getopts "s:bnp:r:h" o; do
    case $o in
        s) spec=$OPTARG ;; b) build=1 ;; n) noflash=1 ;; p) preset=$OPTARG ;; r) rtt=$OPTARG ;;
        *) sed -n '2,8s/^# \{0,1\}//p' "$0"; [[ $o == h ]] && exit 0; exit 2 ;;
    esac
done
[[ -f $spec ]] || setup_error "check file not found: '$spec' (use -s specs/<spec>.hil.json)"
seconds="$(python3 "$root/scripts/hil_check.py" --capture-seconds "$spec")" || exit 2
source "$root/scripts/env.sh"
name="$(basename "$spec" .json)"; name="${name%.hil}"
out="$root/build/hil"; mkdir -p "$out"

if [[ -n $rtt ]]; then
    [[ -f $rtt ]] || setup_error "capture not found: $rtt"
    echo "Offline: checking saved capture $rtt (no build, flash or capture)"
else
    # Probe present? (SEGGER USB vendor ID 1366)
    grep -qsi '^1366$' /sys/bus/usb/devices/*/idVendor ||
        setup_error "no J-Link/J-Trace on USB. Connect it to this machine (VM: Removable Devices) and power the board."
    command -v JLinkRTTLoggerExe >/dev/null || command -v openocd >/dev/null ||
        setup_error "no J-Link software or OpenOCD. Run ./scripts/setup_linux.sh."
    if ((build)); then "$root/scripts/build.sh" -i -p "$preset" || setup_error "build failed"; fi
    if ((!noflash)); then
        log="$("$root/scripts/flash.sh" -p "$preset" 2>&1)" || { tail -15 <<<"$log"; setup_error "flash failed"; }
        echo "Flashed build/$preset/stm32f407_blinky.hex"
    fi
    rtt="$out/$name.rtt.txt"
    rm -f "$rtt"
    if command -v JLinkRTTLoggerExe >/dev/null; then
    # The logger stops at a key press, so give it a stdin that stays open and silent.
    exec 3<> <(:)
    JLinkRTTLoggerExe -Device "$device" -If SWD -Speed "$speed" -RTTChannel 0 "$rtt" <&3 >"$out/$name.logger.txt" 2>&1 &
    pid=$!
    sleep "$seconds"
    kill -0 "$pid" 2>/dev/null || { tail -5 "$out/$name.logger.txt"; setup_error "JLinkRTTLogger exited early. Probe connected, board powered?"; }
    kill -INT "$pid"; sleep 0.5; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
    else
        "$root/scripts/rtt_openocd.sh" "$seconds" >"$rtt" 2>"$out/$name.logger.txt" ||
            { tail -5 "$out/$name.logger.txt"; setup_error "RTT capture failed. Probe connected, board powered?"; }
    fi
    [[ -f $rtt ]] || setup_error "no RTT capture written"
    echo "Captured $seconds s of RTT -> $rtt"
fi
python3 "$root/scripts/hil_check.py" "$spec" "$rtt" "$out/$name.report.txt"
