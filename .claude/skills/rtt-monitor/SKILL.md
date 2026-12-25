---
name: rtt-monitor
description: Read the board's printf/RTT output - capture it to a file for analysis, or open a live terminal for a human. Use when debugging behaviour, checking what the firmware prints, or when the user wants to watch the output.
---

# RTT output

The firmware prints with `printf` (`src/Segger/rtt_printf.c`) into the SEGGER RTT buffer,
channel 0. The J-Trace reads it while the CPU runs; no UART is involved.

On Linux use: `./scripts/rtt_openocd.sh 5 > build/rtt_capture.txt` to capture 5 s, `./scripts/monitor.sh` for a human.
Same meaning, output and exit codes as the Windows commands below.

## Capture to a file (for Claude)

```
$log = "build\rtt_capture.txt"
$p = Start-Process "C:\Program Files\SEGGER\JLink_V818\JLinkRTTLogger.exe" -ArgumentList "-Device STM32F407VE -If SWD -Speed 4000 -RTTChannel 0 $log" -PassThru -WindowStyle Hidden
Start-Sleep -Seconds 5; Stop-Process -Id $p.Id -Force
Get-Content $log -Tail 40
```

Prefer the `hil-test` skill when the goal is pass/fail against a spec.

## Live terminal (for the human)

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\monitor.ps1
```

Opens SEGGER J-Link RTT Viewer, auto-connected to `STM32F407VE`. `-Putty` uses PuTTY on the
J-Link RTT telnet port `127.0.0.1:19021` instead. These are GUI windows: only start one when
the user asks to watch output.

## Reading RAM directly

Globals such as `g_blinks` or `g_os_task_overruns` can be read without stopping the CPU:
find the address with `arm-none-eabi-nm build\debug\stm32f407_blinky.elf`, then J-Link
Commander `mem32 <addr> <count>`. Peripheral registers read garbage while the core sleeps
in WFI: halt first (`h`), read, then `g`.

## Notes

- Text written while no host is reading is dropped once the 1 KB buffer is full, so the
  first lines after a reset can be missing or cut.
- At most 127 characters per printf call; no `%f`.
