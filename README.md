# STM32F407 Eval: closed-loop bare-metal workflow

Minimal blinky for the **SEGGER Cortex-M Trace Reference Board** (STM32F407VE, 512 KB flash,
12 MHz HSE) debugged with a **SEGGER J-Trace PRO**. No HAL or CMSIS: registers only, running on
**FreeRTOS V11.3.3** with static allocation only (no heap).

What it does: runs on the 16 MHz HSI with four periodic FreeRTOS tasks (1 ms, 10 ms,
100 ms, 1 s; `src/Os/os_tasks.c`). The 100 ms task toggles LED3 (PA10); the 1 s task
toggles LED1 (PA8) and LED2 (PA9) in anti-phase and prints a heartbeat over RTT
(`blink N @ T ms`). LED1..LED3 are silkscreen LED0..LED2 on the board.

## FreeRTOS

- Kernel source: `src/Os/FreeRTOS-Kernel` (V11.3.3, MIT), GCC `ARM_CM4F` port.
- Config: `src/Config/FreeRTOSConfig.h`. `configSUPPORT_STATIC_ALLOCATION 1`,
  `configSUPPORT_DYNAMIC_ALLOCATION 0`, so no `heap_x.c` is linked. Create tasks, queues,
  semaphores and timers with the `...Static()` APIs and your own buffers.
- 1 ms tick from SysTick. FreeRTOS owns SysTick, PendSV and SVC (mapped to the vector
  names in `startup.c` by `#define`s at the end of the config).
- Interrupts that call `...FromISR()` APIs must have priority 5..15 (numerically).
- `src/Os/os_hooks.c`: static memory for the idle and timer tasks, stack overflow trap.
  `configASSERT` and stack overflow both stop at a `bkpt` in the debugger.

## Tools

| Tool | Version | Where |
|------|---------|-------|
| Arm GNU Toolchain (arm-none-eabi-gcc) | 14.2.Rel1 | `C:\Program Files (x86)\Arm GNU Toolchain arm-none-eabi\14.2 rel1\bin` |
| CMake + Ninja | 4.3 (bundled with Visual Studio) | `...\Common7\IDE\CommonExtensions\Microsoft\CMake\` |
| SEGGER J-Link Software | V8.18 | `C:\Program Files\SEGGER\JLink_V818` |

On Linux, see [Linux](#linux) below: nothing to install by hand.

On Windows, put those three `bin` folders on `PATH` (or set `ARM_GCC_ROOT` for the compiler).

## Build

The script finds GCC, CMake and Ninja itself, no PATH setup needed.

```powershell
.\scripts\build.ps1 -i         # incremental build: only what changed (also the default)
.\scripts\build.ps1 -r         # rebuild: wipe build\debug and compile everything
.\scripts\build.ps1 -i -f      # build, then flash and run (-f works with -r too)
```

Or by hand, with the tools on `PATH`: `cmake --preset debug` then `cmake --build --preset debug`.

Output: `build/debug/stm32f407_blinky.elf`, `.hex`, `.bin`, `.map`.

## Flash and run

```powershell
.\scripts\flash.ps1
```

Programs the hex over SWD, resets, and starts the core.

## Linux

Same project, same steps, with `.sh` scripts next to the `.ps1` ones (64-bit x86, tested on
Ubuntu 24.04). All tools live in `toolchain/` inside this folder. It is not in git; the
setup script fills it with the same GCC and CMake versions as on Windows.

| Step | Windows | Linux |
|------|---------|-------|
| Get the tools (once) | install them, see Tools | `./scripts/setup_linux.sh` |
| Incremental build | `.\scripts\build.ps1 -i` | `./scripts/build.sh -i` |
| Rebuild | `.\scripts\build.ps1 -r` | `./scripts/build.sh -r` |
| Release build | `-Preset release` | `-p release` |
| Build and flash | `.\scripts\build.ps1 -i -f` | `./scripts/build.sh -i -f` |
| Flash and run | `.\scripts\flash.ps1` | `./scripts/flash.sh` |
| HIL gate | `.\scripts\hil_test.ps1 -Spec <file> -Build` | `./scripts/hil_test.sh -s <file> -b` |
| Watch printf output | `.\scripts\monitor.ps1` | `./scripts/monitor.sh` |

- **Flashing** uses OpenOCD through the J-Trace and reads the flash back to verify it.
  If the SEGGER J-Link software is in `toolchain/jlink`, the scripts use that instead. It is
  optional: download `JLink_Linux_V818_x86_64.tgz` from segger.com into `~/Downloads` and run
  `setup_linux.sh` again.
- **In a VMware VM**, hand the probe to Linux first: VM > Removable Devices > SEGGER J-Trace >
  Connect. `lsusb | grep 1366` then shows it.
- `source scripts/env.sh` puts the tools on `PATH` for use by hand (gdb, nm, openocd).

## printf and the RTT terminal

`printf`, `puts`, `putchar` (and `snprintf`/`vsnprintf`) are provided by
`src/Segger/rtt_printf.c` and print over RTT through the J-Trace, with no UART or extra wires.
Just `#include <stdio.h>` and call `printf("x = %d\r\n", x);` from any task. Use `\r\n`
line ends. No `%f` (no floats); at most 127 characters per call. No C-library heap is linked.

To see the output on the PC:

```powershell
.\scripts\monitor.ps1
```

This opens SEGGER **J-Link RTT Viewer**, auto-connected to `STM32F407VE` over USB (SWD,
4000 kHz). It has a tab per RTT channel, keyboard input and logging.

`.\scripts\monitor.ps1 -Putty` uses PuTTY instead: it starts the J-Link GDB server in the
background (without halting or resetting the board) and opens PuTTY on its RTT telnet port
`127.0.0.1:19021` (Raw). Closing PuTTY stops the server.

## Check it runs

Other RTT viewers:

```powershell
& "C:\Program Files\SEGGER\JLink_V818\JLinkRTTViewer.exe"
```

(device `STM32F407VE`, SWD, 4000 kHz), or `JLinkRTTLogger.exe -Device STM32F407VE -If SWD -Speed 4000 -RTTChannel 0 rtt.txt`.

Counters in RAM (`g_blinks`, `xTickCount`, see `arm-none-eabi-nm build/debug/stm32f407_blinky.elf`)
can be read live with J-Link Commander `mem32`. Read peripheral registers (GPIOA at
0x40020000) after a halt (`h`), then resume with `g`.

## Layout

```
cmake/arm-none-eabi-gcc.cmake   toolchain file
linker/STM32F407VE.ld           memory map
src/Startup/startup.c           vector table, .data/.bss init, FPU enable
src/main.c                      init, create tasks, start scheduler
src/App/App.c / App.h           App_Task1ms/10ms/100ms/1s bodies (LED3 100 ms, LED1/2 1 s)
src/App/Led/Led.c / Led.h       board LEDs LED1..3 -> GPIO pins, on/off/toggle
src/Config/FreeRTOSConfig.h     FreeRTOS configuration (static only)
src/Os/os_hooks.c               idle/timer task memory, stack overflow hook
src/Os/os_tasks.c / os_tasks.h  periodic tasks 1 ms/10 ms/100 ms/1 s, overrun counters
src/McuDrv/Gpio/Gpio.c / Gpio.h GPIO driver: output init, write, toggle (atomic BSRR)
src/Os/FreeRTOS-Kernel          FreeRTOS kernel V11.3.3 + ARM_CM4F port
src/Segger/rtt.c / rtt.h        minimal SEGGER-RTT-compatible up channel
src/Segger/rtt_printf.c         printf/puts/putchar/snprintf over RTT, no heap
scripts/flash.ps1               J-Link flash + reset + go
scripts/*.sh                    Linux versions of the .ps1 scripts (see Linux above)
scripts/setup_linux.sh          download the Linux tools into toolchain/
scripts/openocd.cfg             OpenOCD setup: J-Trace, SWD, STM32F4
toolchain/                      Linux tools (not in git)
scripts/monitor.ps1             RTT terminal for printf output (RTT Viewer, or -Putty)
scripts/hil_test.ps1            HIL gate: flash, capture RTT, check a spec's .hil.json
specs/                          feature specs (SPEC-NNN-*.md) + HIL checks (*.hil.json)
CLAUDE.md                       rules Claude follows in this repo
.claude/agents/                 Claude agents (roles): firmware-dev, hil-tester, reviewer
.claude/skills/                 Claude skills (procedures): build-flash, hil-test, rtt-monitor
.claude/settings.json           commands Claude may run without asking
```

Every `.c`/`.h` under `src/` is built, and every folder holding a header is an
include path. Include project headers by bare name only (`#include "Led.h"`, not
`#include "Led/Led.h"`), and keep header names unique; the configure step fails
otherwise (`cmake/include_rules.cmake`). `src/Os/FreeRTOS-Kernel` is exempt from
the bare-name rule.

## Spec-driven work with Claude

Write *what* you want as a spec, and let Claude implement and verify it on the board.

| File type | Folder | Meaning |
|-----------|--------|---------|
| Spec | `specs/SPEC-NNN-<slug>.md` | what must be built: requirements R1.., acceptance criteria AC1.. |
| HIL checks | `specs/SPEC-NNN-<slug>.hil.json` | how the board proves it: regex checks on RTT output |
| Agent | `.claude/agents/<name>.md` | a role (who): own prompt, tools, model |
| Skill | `.claude/skills/<name>/SKILL.md` | a procedure (how): build, flash, test steps |
| Rules | `CLAUDE.md` | project rules and definition of done, read by every session and agent |

Workflow:

1. Copy `specs/_TEMPLATE.md` and `specs/_TEMPLATE.hil.json` to `specs/SPEC-NNN-<slug>.*` and
   fill them in.
2. Ask Claude: "Implement specs/SPEC-NNN-<slug>.md". Following `CLAUDE.md`, it delegates to
   `firmware-dev` (code + build), `hil-tester` (runs the gate on the board) and `reviewer`,
   loops until the gate passes, and commits on a `spec/SPEC-NNN-<slug>` branch.
3. The gate by hand:
   ```powershell
   .\scripts\hil_test.ps1 -Spec specs\SPEC-001-blink-100ms.hil.json -Build
   ```
   Exit 0 = PASS, 1 = FAIL, 2 = setup error (probe missing). Capture and report go to
   `build\hil\`.

`specs/SPEC-002-led-runtime-check.hil.json` is the runtime check of the whole demo: it reads
the printf output through the J-Trace and checks the rates and on/off states of LED1..LED3
and the overruns of all four tasks. The times are the chip's own, so it cannot tell a slow
clock from a correct one, and it cannot see whether an LED really lights up.
Windows: `.\scripts\hil_test.ps1 -Spec specs\SPEC-002-led-runtime-check.hil.json -Build`.
Linux: `./scripts/hil_test.sh -s specs/SPEC-002-led-runtime-check.hil.json -b`.

Agents and skills that should apply to *every* project (not just this repo) go in
`C:\Users\<you>\.claude\agents\` and `C:\Users\<you>\.claude\skills\` instead.
