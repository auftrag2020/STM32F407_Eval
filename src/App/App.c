/* Application layer: the work done in each periodic task. */
#include <stdint.h>
#include <stdio.h>
#include "App.h"
#include "FreeRTOS.h"
#include "task.h"
#include "rtt.h"
#include "Led.h"
#include "os_tasks.h"

volatile uint32_t g_blinks; /* 1 s heartbeats (LED1/LED2 toggles), readable via J-Link */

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

/* LED3 toggles every 100 ms.
 * For the HIL gate, per toggle: SPEC-001 "T100 <n> @ <ms> ms", SPEC-002 "LED3 <n> = <0|1>". */
void App_Task100ms(void)
{
    Led_Toggle(LED3);
    s_t100_count++;
    printf("T100 %lu @ %lu ms\r\n", (unsigned long)s_t100_count,
           (unsigned long)(xTaskGetTickCount() * portTICK_PERIOD_MS));
    printf("LED3 %lu = %lu\r\n", (unsigned long)s_t100_count, (unsigned long)Led_Get(LED3));
}

/* LED1 and LED2 toggle every second in anti-phase: one on while the other is off.
 * Heartbeat over RTT. SPEC-002: "LEDS <n> LED1=<0|1> LED2=<0|1>" per toggle, for the HIL gate. */
void App_Task1s(void)
{
    Led_Toggle(LED1);
    Led_Toggle(LED2);
    g_blinks++;
    printf("blink %lu @ %lu ms, stack free %lu words\r\n",
           (unsigned long)g_blinks,
           (unsigned long)(xTaskGetTickCount() * portTICK_PERIOD_MS),
           (unsigned long)uxTaskGetStackHighWaterMark(NULL));
    printf("LEDS %lu LED1=%lu LED2=%lu\r\n", (unsigned long)g_blinks,
           (unsigned long)Led_Get(LED1), (unsigned long)Led_Get(LED2));
    printf("overruns 1ms=%lu 10ms=%lu 100ms=%lu 1s=%lu\r\n",
           (unsigned long)g_os_task_overruns[OS_TASK_1MS],
           (unsigned long)g_os_task_overruns[OS_TASK_10MS],
           (unsigned long)g_os_task_overruns[OS_TASK_100MS],
           (unsigned long)g_os_task_overruns[OS_TASK_1S]);
}
