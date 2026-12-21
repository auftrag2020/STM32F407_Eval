/* Periodic task runner: one FreeRTOS task per period, statically allocated.
 * Each runs its App_TaskXxx() at a fixed rate with xTaskDelayUntil. */
#include "os_tasks.h"
#include "FreeRTOS.h"
#include "task.h"
#include "App.h"

#define OS_TASK_STACK_WORDS 256u

typedef struct {
    const char *name;
    uint32_t period_ms;
    UBaseType_t priority;
    void (*body)(void);
} OsTaskCfg;

/* Rate-monotonic: the shorter the period, the higher the priority. All stay
 * below the FreeRTOS timer task (configTIMER_TASK_PRIORITY = 7). */
static const OsTaskCfg s_cfg[OS_TASK_COUNT] = {
    [OS_TASK_1MS]   = { "Task1ms",   1u,    tskIDLE_PRIORITY + 6, App_Task1ms },
    [OS_TASK_10MS]  = { "Task10ms",  10u,   tskIDLE_PRIORITY + 5, App_Task10ms },
    [OS_TASK_100MS] = { "Task100ms", 100u,  tskIDLE_PRIORITY + 4, App_Task100ms },
    [OS_TASK_1S]    = { "Task1s",    1000u, tskIDLE_PRIORITY + 3, App_Task1s },
};

static StaticTask_t s_tcb[OS_TASK_COUNT];
static StackType_t s_stack[OS_TASK_COUNT][OS_TASK_STACK_WORDS];

volatile uint32_t g_os_task_overruns[OS_TASK_COUNT];

static void PeriodicTask(void *arg)
{
    OsTaskId id = (OsTaskId)(uintptr_t)arg;
    const OsTaskCfg *cfg = &s_cfg[id];
    const TickType_t period = pdMS_TO_TICKS(cfg->period_ms);
    TickType_t last_wake = xTaskGetTickCount();

    for (;;) {
        cfg->body();
        /* pdFALSE: the next release time had already passed, so no wait. */
        if (xTaskDelayUntil(&last_wake, period) == pdFALSE) {
            g_os_task_overruns[id]++;
        }
    }
}

void Os_CreateTasks(void)
{
    for (uint32_t i = 0; i < OS_TASK_COUNT; i++) {
        TaskHandle_t h = xTaskCreateStatic(PeriodicTask, s_cfg[i].name, OS_TASK_STACK_WORDS,
                                           (void *)(uintptr_t)i, s_cfg[i].priority,
                                           s_stack[i], &s_tcb[i]);
        configASSERT(h != NULL);
    }
}
