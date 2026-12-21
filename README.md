# STM32F407 Eval: closed-loop bare-metal workflow

Minimal blinky for the **SEGGER Cortex-M Trace Reference Board** (STM32F407VE, 512 KB flash,
12 MHz HSE) debugged with a **SEGGER J-Trace PRO**. No HAL or CMSIS: registers only, running on
**FreeRTOS V11.3.3** with static allocation only (no heap).

What it does: runs on the 16 MHz HSI with four periodic FreeRTOS tasks (1 ms, 10 ms,
100 ms, 1 s; `src/Os/os_tasks.c`). The 100 ms task blinks LED1 (PA8) and LED2 (PA9)
in anti-phase; the 1 s task toggles LED3 (PA10) and prints a heartbeat over RTT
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

Put those three `bin` folders on `PATH` (or set `ARM_GCC_ROOT` for the compiler).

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

## Check it runs

RTT output:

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
src/App/App.c / App.h           App_Task1ms/10ms/100ms/1s bodies (LED1/2 100 ms, LED3 1 s)
src/App/Led/Led.c / Led.h       board LEDs LED1..3 -> GPIO pins, on/off/toggle
src/Config/FreeRTOSConfig.h     FreeRTOS configuration (static only)
src/Os/os_hooks.c               idle/timer task memory, stack overflow hook
src/Os/os_tasks.c / os_tasks.h  periodic tasks 1 ms/10 ms/100 ms/1 s, overrun counters
src/McuDrv/Gpio/Gpio.c / Gpio.h GPIO driver: output init, write, toggle (atomic BSRR)
src/Os/FreeRTOS-Kernel          FreeRTOS kernel V11.3.3 + ARM_CM4F port
src/Segger/rtt.c / rtt.h        minimal SEGGER-RTT-compatible up channel
scripts/flash.ps1               J-Link flash + reset + go
```

Every `.c`/`.h` under `src/` is built, and every folder holding a header is an
include path. Include project headers by bare name only (`#include "Led.h"`, not
`#include "Led/Led.h"`), and keep header names unique; the configure step fails
otherwise (`cmake/include_rules.cmake`). `src/Os/FreeRTOS-Kernel` is exempt from
the bare-name rule.
