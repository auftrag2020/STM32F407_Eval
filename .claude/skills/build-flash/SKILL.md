---
name: build-flash
description: Build the STM32F407 firmware with Arm GCC/CMake/Ninja and flash it to the board through the J-Trace. Use whenever code under src/ changed and must be compiled, checked for warnings, or put on the hardware.
---

# Build and flash

On Linux use: `./scripts/build.sh -i` (or `-r`), `./scripts/flash.sh`, or both: `./scripts/build.sh -i -f`.
Same meaning, output and exit codes as the Windows commands below.

## Build

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build.ps1 -i
```

- `-i` incremental (default), `-r` full rebuild (use before declaring a spec done).
- Output: `build\debug\stm32f407_blinky.elf/.hex/.bin/.map`.
- Each compile step prints `[OK]`, `[WARNING]` or `[ERROR]`. Treat any `[WARNING]` as a
  failure: fix it, do not suppress it with pragmas or by removing `-Wextra`.
- Configure errors about includes come from `cmake/include_rules.cmake`: use bare header
  names (`#include "Led.h"`) and keep header names unique.
- The memory table at the end shows FLASH/RAM use. Report it if RAM grows by more than 2 KB.

## Flash

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\flash.ps1
```

- Programs `build\debug\stm32f407_blinky.hex` over SWD (4000 kHz), resets, runs.
- Or both in one go: `build.ps1 -i -f`.
- `Cannot connect to J-Link`: the probe is unplugged or the board is unpowered. This is an
  environment problem; report it and stop. Do not change scripts or code because of it.
- `Could not find core` / `Target voltage too low`: board power. Same handling.

## Done when

Build exits 0 with no `[WARNING]` lines, and (if flashed) the flash script exits 0.
