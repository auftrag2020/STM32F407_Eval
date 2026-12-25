#!/usr/bin/env bash
# Build the firmware with Arm GCC + CMake + Ninja (Linux twin of build.ps1).
# Usage: ./scripts/build.sh [-i | -r] [-f] [-p debug|release]
#   -i  incremental build: recompile only what changed (default)
#   -r  rebuild: delete the build folder and compile everything
#   -f  flash the board after a successful build
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
inc=0 rebuild=0 flash=0 preset=debug
while getopts "irfp:h" o; do
    case $o in
        i) inc=1 ;; r) rebuild=1 ;; f) flash=1 ;; p) preset=$OPTARG ;;
        *) sed -n '2,6s/^# \{0,1\}//p' "$0"; [[ $o == h ]] && exit 0; exit 1 ;;
    esac
done
((inc && rebuild)) && { echo "Use either -i (incremental) or -r (rebuild), not both." >&2; exit 1; }
[[ $preset == debug || $preset == release ]] || { echo "Unknown preset '$preset' (debug or release)." >&2; exit 1; }
source "$root/scripts/env.sh"
if [[ ! -x "$root/toolchain/gcc/bin/arm-none-eabi-gcc" || ! -x "$root/toolchain/cmake/bin/cmake" || ! -x "$root/toolchain/ninja/ninja" ]]; then
    echo "Build tools missing in toolchain/. Run ./scripts/setup_linux.sh first." >&2; exit 1
fi

if [[ -t 1 ]]; then red=$'\e[31m' grn=$'\e[32m' yel=$'\e[33m' cyn=$'\e[36m' gry=$'\e[90m' off=$'\e[0m'
else red='' grn='' yel='' cyn='' gry='' off=''; fi

# Joins Ninja's "[1/7] Building ..." line with the [OK]/[WARNING]/[ERROR] tag that
# cmake/build_report.cmake prints for the same step, and colours the diagnostics.
format_build() {
    local line pending='' block='' skip=0 col
    local step='^(\[[0-9]+/[0-9]+\]) (.*)$' tag='^\[(OK|WARNING|ERROR)\] ' diag='^(.+): (fatal error|error|warning|note): (.*)$'
    while IFS= read -r line; do
        line=${line//"$root/"/}
        ((skip)) && { skip=0; continue; }              # command echoed after FAILED:
        if [[ $line =~ $step ]]; then
            [[ -n $pending ]] && echo "$pending"
            pending=$line block=''
        elif [[ $line == "FAILED: "* ]]; then skip=1
        elif [[ $line == "ninja: no work to do." ]]; then
            echo "${grn}[OK]${off} Up to date: no source changed since the last build. Use -r to rebuild all."
        elif [[ $line =~ $tag && -n $pending ]]; then
            block=${BASH_REMATCH[1]}
            case $block in OK) col=$grn ;; WARNING) col=$yel ;; *) col=$red ;; esac
            echo "${pending%% *} ${col}[$block]${off} ${pending#* }"
            pending=''
        else
            [[ -n $pending ]] && { echo "$pending"; pending=''; }
            if [[ $line =~ $diag ]]; then
                case ${BASH_REMATCH[2]} in
                    warning) echo "${yel}WARNING: ${BASH_REMATCH[1]}: ${BASH_REMATCH[3]}${off}" ;;
                    note)    echo "${gry}   note: ${BASH_REMATCH[1]}: ${BASH_REMATCH[3]}${off}" ;;
                    *)       echo "${red}ERROR: ${BASH_REMATCH[1]}: ${BASH_REMATCH[3]}${off}" ;;
                esac
            else echo "$line"; fi
        fi
    done
    [[ -n $pending ]] && echo "$pending"
    return 0
}

start=$(date +%s%N)
finish() {   # finish [failure message]
    local ms=$(( ($(date +%s%N) - start) / 1000000 ))
    printf '%sTotal build time: %d.%02d s%s\n' "$cyn" $((ms / 1000)) $((ms % 1000 / 10)) "$off"
    [[ $# -eq 0 ]] || { echo "$red$1$off"; exit 1; }
}
cd "$root" || exit 1
((rebuild)) && rm -rf "build/$preset"
# Configure every time: this re-scans src/ for added or moved files. Its output
# is shown only if it fails.
log="$(cmake --preset "$preset" 2>&1)" || { echo "$log"; finish "CMake configure failed"; }
if ((rebuild)); then echo "${cyn}Full rebuild ($preset)$off"; else echo "${cyn}Incremental build ($preset)$off"; fi
cmake --build --preset "$preset" 2>&1 | format_build
[[ ${PIPESTATUS[0]} -eq 0 ]] || finish "Build failed"
echo "${grn}Built build/$preset/stm32f407_blinky.hex$off"
finish
if ((flash)); then exec "$root/scripts/flash.sh" -p "$preset"; fi
