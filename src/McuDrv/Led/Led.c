/* LED driver for STM32F407, bare-metal registers, no HAL. */
#include "Led.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

/* RCC */
#define RCC_BASE        0x40023800u
#define RCC_AHB1ENR     REG32(RCC_BASE + 0x30)

/* GPIO: port n lives at 0x40020000 + n * 0x400 (A=0, B=1, ... I=8). */
#define GPIO_BASE(n)    (0x40020000u + (n) * 0x400u)
#define GPIO_MODER(n)   REG32(GPIO_BASE(n) + 0x00)
#define GPIO_ODR(n)     REG32(GPIO_BASE(n) + 0x14)

volatile uint32_t g_blinks;

void Led_Init(void)
{
    RCC_AHB1ENR |= (1u << LED_PORT);
    (void)RCC_AHB1ENR; /* read back: wait for clock to come up */

    uint32_t moder = GPIO_MODER(LED_PORT);
    for (uint32_t pin = 0; pin < 16; pin++) {
        if (LED_MASK & (1u << pin)) {
            moder &= ~(3u << (pin * 2));
            moder |= (1u << (pin * 2)); /* general-purpose output */
        }
    }
    GPIO_MODER(LED_PORT) = moder;
}

uint32_t Led_Blink(void)
{
    GPIO_ODR(LED_PORT) ^= LED_MASK;
    return ++g_blinks;
}