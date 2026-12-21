#ifndef OS_TASKS_H
#define OS_TASKS_H

#include <stdint.h>

/* Periodic tasks: 1 ms, 10 ms, 100 ms, 1 s. Each calls its App_TaskXxx()
 * at a fixed rate (xTaskDelayUntil, no drift). Faster task = higher priority. */
typedef enum {
    OS_TASK_1MS,
    OS_TASK_10MS,
    OS_TASK_100MS,
    OS_TASK_1S,
    OS_TASK_COUNT
} OsTaskId;

/* Times each task missed its deadline (its App_TaskXxx() ran longer than the
 * period, or it was starved). Readable via J-Link; should stay 0. */
extern volatile uint32_t g_os_task_overruns[OS_TASK_COUNT];

/* Create the periodic tasks. Call before vTaskStartScheduler(). */
void Os_CreateTasks(void);

#endif /* OS_TASKS_H */
