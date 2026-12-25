# CLAUDE.md: STM32F407_Eval

Standing rules for Claude in this repo. Read at the start of every session.
Humans: see README.md for the same facts in tutorial form.

## Where things live (Claude configuration)

| Path | What it is | Who reads it |
|------|------------|--------------|
| `CLAUDE.md` (this file) | Project rules, always loaded | every Claude session and agent |
| `.claude/agents/<name>.md` | **Agents** (subagents): a role with its own prompt, tool list and model. One file per agent. | the main session, when it delegates |
| `.claude/skills/<name>/SKILL.md` | **Skills**: a reusable procedure (how to build, flash, test). One folder per skill; helper files may sit next to `SKILL.md`. | any session or agent, when the task matches |
| `.claude/settings.json` | Shared permissions (allowlist of commands that run without asking) | Claude Code |
| `.claude/settings.local.json` | Personal overrides, not committed | Claude Code |
| `specs/SPEC-NNN-<slug>.md` | **Specs**: what to build, with numbered requirements and acceptance criteria | firmware-dev, hil-tester, reviewer |
| `specs/SPEC-NNN-<slug>.hil.json` | Machine-readable HIL checks for that spec | `scripts/hil_test.ps1` |

Rule of thumb: an **agent** is *who* does the work, a **skill** is *how* a step
is done, a **spec** is *what* must be true when it is done.

## Target and toolchain

- Board: SEGGER Cortex-M Trace Reference Board V1.4, **STM32F407VE** (512 KB flash,
  128 KB SRAM, 64 KB CCM), 12 MHz HSE (unused), runs on 16 MHz HSI.
- LEDs: LED1..3 = PA8..PA10, active high. PA9/PA10 are also USART1, so no UART console.
- Probe: SEGGER J-Trace PRO on USB, SWD 4000 kHz, J-Link device name `STM32F407VE`.
- Toolchain: Arm GNU Toolchain 14.2.Rel1, CMake + Ninja, SEGGER J-Link V8.18.
  The scripts find them; never hard-code tool paths in CMake.
- OS: FreeRTOS V11.3.3 in `src/Os/FreeRTOS-Kernel` (third-party, do not edit).

## Commands (the only way to build, flash, test)

| Step | Command | Result |
|------|---------|--------|
| Build (incremental) | `.\scripts\build.ps1 -i` | `build\debug\stm32f407_blinky.{elf,hex,bin,map}` |
| Rebuild | `.\scripts\build.ps1 -r` | same, from scratch |
| Flash + run | `.\scripts\flash.ps1` | exit 0 = flashed |
| HIL gate | `.\scripts\hil_test.ps1 -Spec specs\<spec>.hil.json [-Build] [-NoFlash]` | exit 0 PASS, 1 FAIL, 2 setup error; log in `build\hil\` |
| Watch output (human) | `.\scripts\monitor.ps1` | opens J-Link RTT Viewer |

On Linux use the twins, with tools from `toolchain/` (filled by `./scripts/setup_linux.sh`,
not in git): `./scripts/build.sh -i|-r [-f]`, `./scripts/flash.sh`,
`./scripts/hil_test.sh -s specs/<spec>.hil.json [-b] [-n]`, `./scripts/monitor.sh`. Same
output files and exit codes. Flashing uses OpenOCD, or J-Link if `toolchain/jlink` exists.
Change a `.ps1` and its `.sh` twin together.

On Windows, run scripts with `powershell -NoProfile -ExecutionPolicy Bypass -File <script> ...`
when calling them from a tool. A HIL exit code 2 (no probe, no power) is an
environment problem: report it, never "fix" it in code.

## Coding rules

- C11, bare metal registers, **no HAL, no CMSIS**.
- **Static allocation only.** No `malloc`, no FreeRTOS dynamic APIs; use `xTaskCreateStatic`,
  `xQueueCreateStatic`, ... Newlib's printf family is replaced by `src/Segger/rtt_printf.c`;
  keep it that way (no `%f`).
- Every `.c`/`.h` under `src/` is built automatically; every folder with a header is an
  include path. Include project headers **by bare name** (`#include "Led.h"`), never with a
  folder path. Header names must be unique. `cmake/include_rules.cmake` enforces this.
- Layering: `App/` (application) -> `McuDrv/` (MCU drivers) -> registers. `Os/` owns tasks.
  App code must not touch registers directly; add a driver in `McuDrv/` instead.
- Periodic work goes into `App_Task1ms/10ms/100ms/1s()` (`src/App/App.c`). Task periods and
  priorities are in `src/Os/os_tasks.c`; change them only if a spec says so.
- Builds must have **0 warnings** (`-Wall -Wextra`).
- Diagnostics go out over RTT with `printf("...\r\n")`. A line the HIL gate parses is an
  interface: its format is defined in the spec and must not change silently.

## Definition of done (for any spec)

1. Every requirement R<n> of the spec is implemented.
2. `.\scripts\build.ps1 -r` succeeds with 0 warnings.
3. `.\scripts\hil_test.ps1 -Spec specs\<spec>.hil.json -Build` exits 0 (all checks PASS).
4. The reviewer agent found no blocking issue.
5. The spec's Status is updated, README/CLAUDE.md updated if behaviour or commands changed.
6. Work is committed on a branch named `spec/SPEC-NNN-<slug>`, one commit per logical step,
   message `SPEC-NNN: <what>`. Never commit to `main` directly, never force-push.

## Working without a human

When given a spec to implement, do not stop to ask. Delegate:
`firmware-dev` implements, `hil-tester` runs the gate, `reviewer` reviews.
Loop firmware-dev <-> hil-tester until PASS (at most 5 rounds), then reviewer.
Stop and report (instead of guessing) only if: the spec contradicts itself or these rules,
the HIL gate returns 2, or 5 rounds did not reach PASS.
