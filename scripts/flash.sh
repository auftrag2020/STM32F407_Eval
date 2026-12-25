#!/usr/bin/env bash
# Flash the firmware through the J-Trace over SWD, verify it, then reset and run
# (Linux twin of flash.ps1). Uses the SEGGER J-Link software if toolchain/jlink
# has it, otherwise OpenOCD.
# Usage: ./scripts/flash.sh [-p debug|release] [-s speed_kHz] [-d device]
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
preset=debug speed=4000 device=STM32F407VE
while getopts "p:s:d:h" o; do
    case $o in
        p) preset=$OPTARG ;; s) speed=$OPTARG ;; d) device=$OPTARG ;;
        *) sed -n '2,5s/^# \{0,1\}//p' "$0"; [[ $o == h ]] && exit 0; exit 1 ;;
    esac
done
source "$root/scripts/env.sh"
hex="$root/build/$preset/stm32f407_blinky.hex"
[[ -f $hex ]] || { echo "No firmware at $hex. Run ./scripts/build.sh first." >&2; exit 1; }
if ! command -v JLinkExe >/dev/null; then
    command -v openocd >/dev/null || { echo "No flash tool found. Run ./scripts/setup_linux.sh." >&2; exit 1; }
    # "program" halts, writes, reads back ("verify"), then resets and runs.
    openocd -f "$root/scripts/openocd.cfg" -c "adapter speed $speed" -c "program {$hex} verify reset exit" ||
        { echo "OpenOCD flashing failed" >&2; exit 1; }
    exit 0
fi

cmds="$(mktemp --suffix=.jlink)"
trap 'rm -f "$cmds"' EXIT
printf '%s\n' r h "loadfile \"$hex\"" "verifybin \"${hex%.hex}.bin\" 0x08000000" r g qc > "$cmds"
JLinkExe -NoGui 1 -ExitOnError 1 -AutoConnect 1 -Device "$device" -If SWD -Speed "$speed" -CommandFile "$cmds" ||
    { echo "J-Link flashing failed" >&2; exit 1; }
