/* STM32F407 on FreeRTOS (static allocation only), bare-metal registers, no HAL.
 * Runs on the 16 MHz HSI (reset default). Four periodic tasks (1 ms, 10 ms,
 * 100 ms, 1 s, see os_tasks.c) call the App_TaskXxx() functions in App.c; the
 * 100 ms and 1 s tasks toggle the LEDs, and the 1 s task prints a heartbeat over RTT. */
#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "rtt.h"
#include "App.h"
#include "os_tasks.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

int main(void)
{
    rtt_init();

    /* DBGMCU_CR.DBG_SLEEP: keep debug access alive during WFI. */
    REG32(0xE0042004) |= 1u;

    App_Init();
    rtt_puts("\r\nSTM32F407 FreeRTOS " tskKERNEL_VERSION_NUMBER " up (HSI 16 MHz)\r\n");

    Os_CreateTasks();
    vTaskStartScheduler(); /* starts SysTick, never returns */

    for (;;) {
    }
}
