#ifndef APP_H
#define APP_H

/* Application layer: the work done in each periodic task.
 * Called from the OS task runner (os_tasks.c); keep each call well below its
 * period, and never block in them. */

/* One-time init before the scheduler starts. */
void App_Init(void);

void App_Task1ms(void);
void App_Task10ms(void);
void App_Task100ms(void);
void App_Task1s(void);

#endif /* APP_H */
