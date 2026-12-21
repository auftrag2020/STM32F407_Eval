/* Minimal blinky for STM32F407, bare-metal registers, no HAL.
 * Runs on the 16 MHz HSI (reset default). Toggles LEDs every 100 ms and
 * prints a heartbeat over RTT. g_tick / g_blinks can be read by J-Link. */
#include <stdint.h>
#include "Segger/rtt.h"
#include "Led/Led.h"
#include "Timer/Timer.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

int main(void)
{
    rtt_init();

    /* DBGMCU_CR.DBG_SLEEP: keep debug access alive during WFI. */
    REG32(0xE0042004) |= 1u;

    Timer_Init();

    Led_Init();
    rtt_puts("\r\nSTM32F407 blinky up (HSI 16 MHz)\r\n");

    for (;;) {
        uint32_t blinks = Led_Blink();
        rtt_puts("blink ");
        rtt_put_u32(blinks);
        rtt_puts(" @ ");
        rtt_put_u32(g_tick);
        rtt_puts(" ms\r\n");
        delay_ms(500);
    }
}
