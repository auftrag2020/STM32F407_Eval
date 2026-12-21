/* Application layer: the work done in each periodic task. */
#include <stdint.h>
#include <stdio.h>
#include "App.h"
#include "FreeRTOS.h"
#include "task.h"
#include "rtt.h"
#include "Led.h"
#include "os_tasks.h"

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

static uint32_t s_t100_count; /* Task100ms activations */

/* LED1 and LED2 blink in anti-phase: one on while the other is off.
 * SPEC-001: one "T100 <n> @ <ms> ms" trace line per toggle, for the HIL gate. */
void App_Task100ms(void)
{
    Led_Toggle(LED1);
    Led_Toggle(LED2);
    s_t100_count++;
    printf("T100 %lu @ %lu ms\r\n", (unsigned long)s_t100_count,
           (unsigned long)(xTaskGetTickCount() * portTICK_PERIOD_MS));
}

/* LED3 blinks once per second; heartbeat over RTT. */
void App_Task1s(void)
{
    Led_Toggle(LED3);
    g_blinks++;
    printf("blink %lu @ %lu ms, stack free %lu words\r\n",
           (unsigned long)g_blinks,
           (unsigned long)(xTaskGetTickCount() * portTICK_PERIOD_MS),
           (unsigned long)uxTaskGetStackHighWaterMark(NULL));
    printf("overruns 1ms=%lu 10ms=%lu 100ms=%lu 1s=%lu\r\n",
           (unsigned long)g_os_task_overruns[OS_TASK_1MS],
           (unsigned long)g_os_task_overruns[OS_TASK_10MS],
           (unsigned long)g_os_task_overruns[OS_TASK_100MS],
           (unsigned long)g_os_task_overruns[OS_TASK_1S]);
}
