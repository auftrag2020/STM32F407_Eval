/* SysTick-based millisecond timer for STM32F407, bare-metal registers, no HAL. */
#include "Timer.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

/* SysTick */
#define SYST_CSR        REG32(0xE000E010)
#define SYST_RVR        REG32(0xE000E014)
#define SYST_CVR        REG32(0xE000E018)

volatile uint32_t g_tick;

void SysTick_Handler(void)
{
    g_tick++;
}

void Timer_Init(void)
{
    SYST_RVR = CPU_HZ / 1000u - 1u; /* 1 ms tick */
    SYST_CVR = 0;
    SYST_CSR = 0x7; /* processor clock, interrupt, enable */
}

void delay_ms(uint32_t ms)
{
    uint32_t start = g_tick;
    while ((uint32_t)(g_tick - start) < ms) {
        __asm volatile("wfi");
    }
}
