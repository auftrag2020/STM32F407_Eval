/* Application layer: the work done in each periodic task. */
#include <stdint.h>
#include "App.h"
#include "FreeRTOS.h"
#include "task.h"
#include "rtt.h"
#include "Led.h"

volatile uint32_t g_blinks; /* LED3 toggles (1 s heartbeat), readable via J-Link */

void App_Init(void)
{
    Led_Init();
    /* LED1 and LED2 start in opposite states, so toggling both keeps them alternating. */
    Led_Set(LED1, 1u);
    Led_Set(LED2, 0u);
}

void App_Task1ms(void)
{
}

void App_Task10ms(void)
{
}

/* LED1 and LED2 blink in anti-phase: one on while the other is off. */
void App_Task100ms(void)
{
    Led_Toggle(LED1);
    Led_Toggle(LED2);
}

/* LED3 blinks once per second; heartbeat over RTT. */
void App_Task1s(void)
{
    Led_Toggle(LED3);
    g_blinks++;
    rtt_puts("blink ");
    rtt_put_u32(g_blinks);
    rtt_puts(" @ ");
    rtt_put_u32(xTaskGetTickCount() * portTICK_PERIOD_MS);
    rtt_puts(" ms\r\n");
}
