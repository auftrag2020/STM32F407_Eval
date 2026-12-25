# SPEC-001: 100 ms LED blink task

| Field    | Value |
|----------|-------|
| Status   | Verified on the board 2026-12-25, after the LED rate swap (HIL checks pass; AC6 is manual, LED states are checked by SPEC-002) |
| Owner    | Siwei |
| Depends  | none (FreeRTOS periodic task runner in `src/Os/os_tasks.c`) |
| HIL file | `specs/SPEC-001-blink-100ms.hil.json` |

## Goal

Blink LED3 from a fixed 100 ms FreeRTOS task, and LED1 and LED2 from the 1 s
task, without busy-wait delays, and make the timing observable over RTT so the HIL gate can check it.

## Requirements

- **R1** The FreeRTOS task `Task100ms` shall call `App_Task100ms()` every 100 ms,
  using `xTaskDelayUntil` (no `delay_ms`, no busy waiting).
- **R2** `App_Task100ms()` shall toggle LED3. `App_Task1s()` shall toggle LED1 and
  LED2. They start in opposite states, so they blink in anti-phase.
- **R3** Each activation shall print one RTT line `T100 <n> @ <t> ms`, where `<n>`
  counts activations from 1 and `<t>` is the FreeRTOS tick time in ms.
- **R4** The 1 s task shall print `overruns 1ms=<a> 10ms=<b> 100ms=<c> 1s=<d>`
  from `g_os_task_overruns[]` once per second.
- **R5** No periodic task shall miss a deadline (all overrun counters stay 0).

## Interfaces

- `src/App/App.c`: `App_Task100ms()`, `App_Task1s()`.
- RTT channel 0 lines: `T100 <n> @ <t> ms` (10 per second),
  `overruns 1ms=.. 10ms=.. 100ms=.. 1s=..` (1 per second).
- LED1..3 = PA8..PA10 (see `src/App/Led/Led.h`).

## Constraints

- Static allocation only, no HAL, headers by bare name (see CLAUDE.md).
- Do not change task periods or priorities in `os_tasks.c`.

## Acceptance criteria

| ID  | Criterion | Verified by |
|-----|-----------|-------------|
| AC1 | Firmware boots and prints the FreeRTOS banner | HIL: `boots` |
| AC2 | No assert, HardFault or stack overflow | HIL: `no assert/fault` |
| AC3 | Task100ms period is 100 ms +- 1 ms over >= 40 consecutive activations | HIL: `T100 period 100 ms` |
| AC4 | About 10 T100 lines per second captured (>= 40 in 6 s) | HIL: `T100 rate` |
| AC5 | Overrun counter of the 100 ms task stays 0 | HIL: `no 100 ms overruns` |
| AC6 | LED3 visibly blinks at 5 Hz; LED1 and LED2 swap every 1 s in anti-phase | manual (look at the board) |
| AC7 | Builds with 0 warnings | build |

## Out of scope

- Measuring the LED pins electrically. The period check uses the target's own
  tick timestamps; an external logic analyser / GPIO capture would be the
  independent check in a full HIL rig.

## Notes

The HIL gate drops samples whose counter `<n>` jumps (RTT drops data when no
host reads the buffer, e.g. right after reset), so only consecutive pairs count.
