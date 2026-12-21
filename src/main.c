/* STM32F407 blinky on FreeRTOS (static allocation only), bare-metal registers, no HAL.
 * Runs on the 16 MHz HSI (reset default). A 100 ms periodic task toggles the
 * LEDs and prints a heartbeat over RTT. g_blinks can be read by J-Link. */
#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "rtt.h"
#include "Led.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

#define BLINK_PERIOD_MS   100u
#define BLINK_STACK_WORDS 256u
#define BLINK_PRIORITY    (tskIDLE_PRIORITY + 2)

static StaticTask_t s_blink_tcb;
static StackType_t s_blink_stack[BLINK_STACK_WORDS];

/* Periodic task: vTaskDelayUntil keeps a fixed 100 ms period, no drift. */
static void BlinkTask(void *arg)
{
    (void)arg;
    TickType_t last_wake = xTaskGetTickCount();

    for (;;) {
        uint32_t blinks = Led_Blink();
        rtt_puts("blink ");
        rtt_put_u32(blinks);
        rtt_puts(" @ ");
        rtt_put_u32(xTaskGetTickCount() * portTICK_PERIOD_MS);
        rtt_puts(" ms\r\n");
        vTaskDelayUntil(&last_wake, pdMS_TO_TICKS(BLINK_PERIOD_MS));
    }
}

int main(void)
{
    rtt_init();

    /* DBGMCU_CR.DBG_SLEEP: keep debug access alive during WFI. */
    REG32(0xE0042004) |= 1u;

    Led_Init();
    rtt_puts("\r\nSTM32F407 FreeRTOS " tskKERNEL_VERSION_NUMBER " up (HSI 16 MHz)\r\n");

    TaskHandle_t h = xTaskCreateStatic(BlinkTask, "Blink", BLINK_STACK_WORDS, NULL,
                                       BLINK_PRIORITY, s_blink_stack, &s_blink_tcb);
    configASSERT(h != NULL);

    vTaskStartScheduler(); /* starts SysTick, never returns */

    for (;;) {
    }
}
