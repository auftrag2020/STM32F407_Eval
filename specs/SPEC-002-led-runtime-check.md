# SPEC-002: Verify the LED demo at runtime over RTT

| Field    | Value |
|----------|-------|
| Status   | Verified on the board 2026-12-25 (all 13 HIL checks pass) |
| Owner    | Siwei |
| Depends  | SPEC-001 |
| HIL file | `specs/SPEC-002-led-runtime-check.hil.json` |

## Goal

Let the HIL gate decide, from the firmware's own `printf` output read through the
J-Trace, that all three LEDs switch at the right rate and in the right order.

## Requirements

- **R1** After each toggle of LED3, `App_Task100ms()` shall print
  `LED3 <n> = <s>`: `<n>` is the T100 activation count, `<s>` the LED state (1 = on).
- **R2** After each toggle of LED1 and LED2, `App_Task1s()` shall print
  `LEDS <n> LED1=<a> LED2=<b>`: `<n>` is the `blink` count, `<a>`/`<b>` the LED states.
- **R3** The states shall be read back with `Led_Get()`, not copied from a variable
  or derived from the counter.
- **R4** `App_Task1s()` shall keep printing `blink <n> @ <t> ms, stack free <w> words`,
  with `<n>` counting from 1 and `<t>` the FreeRTOS tick time in ms.
- **R5** No periodic task (1 ms, 10 ms, 100 ms, 1 s) shall miss a deadline.

## Interfaces

- `src/App/App.c`: `App_Task100ms()`, `App_Task1s()`.
- New RTT channel 0 lines: `LED3 <n> = <s>` (10 per second) and
  `LEDS <n> LED1=<a> LED2=<b>` (1 per second). `blink ...` becomes a checked line.
- Expected states, from the start values in `App_Init()` (LED1 on, LED2 off, LED3 off):
  LED3 is on for odd `<n>`; LED1 is off and LED2 on for odd `<n>`.

## Constraints

- Static allocation only, no HAL, headers by bare name (see CLAUDE.md).
- Do not change the SPEC-001 lines, the LED behaviour, or task periods and priorities.

## Acceptance criteria

| ID  | Criterion | Verified by |
|-----|-----------|-------------|
| AC1 | Firmware boots once and keeps running: no reset, crash or hang during the capture | HIL: `boots exactly once`, `no assert/fault`, and the minimum line counts |
| AC2 | 1 s task period is 1000 ms +- 1 ms over >= 13 periods | HIL: `1 s period` |
| AC3 | 100 ms task period is 100 ms +- 1 ms over >= 130 periods | HIL: `100 ms period` |
| AC4 | LED1 and LED2 are never in the same state | HIL: `LED1/LED2 reported`, `LED1/LED2 opposite` |
| AC5 | LED1 (and so LED2) changes state on every 1 s activation | HIL: `LED1 toggles each 1 s` |
| AC6 | LED3 changes state on every 100 ms activation | HIL: `LED3 reported`, `LED3 toggles each 100 ms` |
| AC7 | Overrun counters of all four tasks stay 0 | HIL: `no ... overruns` (4 checks) |
| AC8 | Builds with 0 warnings | build |

## Out of scope

- The light itself. `Led_Get()` reads the GPIO output register, so the gate proves what the
  software commands, not that the pin is in output mode or that the wiring or the LED
  works. Look at the board for that.
- Glitches between two prints. States are read once, right after each toggle.
- Clock accuracy. `<t>` comes from the chip's own tick. If the chip's clock ran 5 % slow,
  every period would still read 1000 ms.

## Notes

The toggle checks compare the state with whether `<n>` is odd or even, so lines lost by RTT
do not matter, and a missed or doubled toggle turns every later line wrong.
An `absent` check also passes when there are no lines at all; the two `reported` checks
make sure there are.

The fault handlers print nothing, they only stop the CPU. A crash therefore shows up as
output that ends early, which the minimum counts catch (about 150 LED3 and 15 LEDS lines
fit in 15 s). A crash in roughly the last 2 s of the capture can still be missed.
