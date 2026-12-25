---
name: hil-test
description: Run the hardware-in-the-loop gate for a spec - flash the board, capture its RTT output and check it against specs/<spec>.hil.json. Use to verify a spec on real hardware, and before calling any spec done.
---

# HIL gate

On Linux use: `./scripts/hil_test.sh -s specs/SPEC-NNN-<slug>.hil.json -b` (`-n` no flash, `-r <capture>` offline).
Same meaning, output and exit codes as the Windows commands below.

## Run

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\hil_test.ps1 -Spec specs\SPEC-NNN-<slug>.hil.json -Build
```

- `-Build` does an incremental build first; `-NoFlash` tests what is already on the board.
- `-RttFile <capture.txt>` re-checks a saved capture with no hardware (e.g. after editing a
  check, or to test the checker itself with a hand-made capture).
- Flow: (build) -> flash -> record RTT for `capture_s` seconds -> evaluate every check.
- Exit code: **0 PASS**, **1 FAIL** (at least one check failed), **2 setup error**
  (no probe on USB, flash failed, bad check file).
- Files: `build\hil\<spec>.rtt.txt` (raw capture), `build\hil\<spec>.report.txt` (table).

## Read the result

Each check prints one line, e.g.
`[PASS] T100 period 100 ms: 58 periods, min 100 / avg 100.0 / max 100 ms (want 100 +- 1)`.
On FAIL, open the `.rtt.txt` capture and quote the relevant lines in your report.

## Writing checks (specs/<spec>.hil.json)

See the header of `scripts/hil_test.ps1` and `specs/_TEMPLATE.hil.json`. Types:

| type | passes when |
|------|-------------|
| `contains` | at least one RTT line matches `pattern` |
| `absent` | no line matches (faults, asserts) |
| `count` | number of matching lines in `[min, max]` |
| `period` | consecutive samples (`n`, `n+1`) are `expected_ms +- tolerance_ms` apart; regex needs named groups `n` and `t` |
| `max` | every captured value (named group `v`) is `<= max` |

Patterns are .NET regular expressions, matched per line. Escape backslashes in JSON (`\\d`).

## Rules

- Never edit a `.hil.json` to make a failing check pass unless the spec itself changed.
- Exit 2 is not a firmware bug: report it ("probe not connected") and stop.
- RTT drops data while no host reads (e.g. right after reset); the `period` check skips
  gaps, so a few missing samples are fine. A missing *banner* line can be such a drop:
  rerun once before treating `boots` as a real failure.
