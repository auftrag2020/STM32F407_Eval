#ifndef TIMER_H
#define TIMER_H

#include <stdint.h>

#define CPU_HZ 16000000u /* HSI, reset default */

extern volatile uint32_t g_tick; /* ms since boot, readable via J-Link */

/* Start SysTick with a 1 ms interrupt. */
void Timer_Init(void);

/* Sleep (WFI) for at least ms milliseconds. Requires Timer_Init(). */
void delay_ms(uint32_t ms);

#endif /* TIMER_H */
