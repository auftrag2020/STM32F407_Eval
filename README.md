# STM32F407 Eval: closed-loop bare-metal workflow

Minimal blinky for the **SEGGER Cortex-M Trace Reference Board** (STM32F407VE, 512 KB flash,
12 MHz HSE) debugged with a **SEGGER J-Trace PRO**. No HAL or CMSIS: registers only, so the
whole build is four small source files.

What it does: runs on the 16 MHz HSI, toggles LED0..LED2 (PA8..PA10) every 100 ms, and prints
a heartbeat over RTT (`blink N @ T ms`).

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

Counters in RAM (`g_blinks`, `g_tick`, see `arm-none-eabi-nm build/debug/stm32f407_blinky.elf`)
can be read live with J-Link Commander `mem32`. Read peripheral registers (GPIOA at
0x40020000) after a halt (`h`), then resume with `g`.

## Layout

```
cmake/arm-none-eabi-gcc.cmake   toolchain file
linker/STM32F407VE.ld           memory map
src/Startup/startup.c           vector table, .data/.bss init, FPU enable
src/main.c                      init + blink loop + RTT heartbeat
src/Led/Led.c / Led.h           LED GPIO init and toggle
src/Timer/Timer.c / Timer.h     SysTick 1 ms tick, delay_ms
src/Segger/rtt.c / rtt.h        minimal SEGGER-RTT-compatible up channel
scripts/flash.ps1               J-Link flash + reset + go
```
