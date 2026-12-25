#!/usr/bin/env bash
# Print the target's RTT output (channel 0) to stdout through OpenOCD, without
# halting or resetting the board. OpenOCD's own messages go to stderr.
# Usage: ./scripts/rtt_openocd.sh [seconds]     no seconds: until Ctrl+C
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$root/scripts/env.sh"
port=19021 seconds=${1:-0}   # timeout 0 = no limit
openocd -f "$root/scripts/openocd.cfg" -c "gdb port disabled; tcl port disabled; telnet port disabled" \
    -c "init; rtt setup 0x20000000 0x20000 {SEGGER RTT}; rtt start; rtt server start $port 0" >&2 &
ocd=$!
trap 'kill "$ocd" 2>/dev/null; wait "$ocd" 2>/dev/null' EXIT
# Connect as soon as the port opens. No separate "is it open?" probe: that would
# already read, and so lose, the first lines.
for _ in {1..100}; do
    kill -0 "$ocd" 2>/dev/null || exit 1
    timeout --foreground "$seconds" nc -d 127.0.0.1 "$port"
    rc=$?
    ((rc == 124)) && exit 0                       # recorded for the full time
    ((rc == 0)) && exit 1                         # OpenOCD closed the connection
    sleep 0.1
done
exit 1
