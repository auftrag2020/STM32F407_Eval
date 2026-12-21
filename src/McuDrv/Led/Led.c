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
#define GPIO_BSRR(n)    REG32(GPIO_BASE(n) + 0x18) /* write 1: bit n sets, bit n+16 resets */

static const uint8_t s_pin[LED_COUNT] = { LED1_PIN, LED2_PIN, LED3_PIN };

void Led_Init(void)
{
    RCC_AHB1ENR |= (1u << LED_PORT);
    (void)RCC_AHB1ENR; /* read back: wait for clock to come up */

    uint32_t moder = GPIO_MODER(LED_PORT);
    for (uint32_t i = 0; i < LED_COUNT; i++) {
        GPIO_BSRR(LED_PORT) = 1u << (s_pin[i] + 16u); /* off before enabling the output */
        moder &= ~(3u << (s_pin[i] * 2u));
        moder |= (1u << (s_pin[i] * 2u)); /* general-purpose output */
    }
    GPIO_MODER(LED_PORT) = moder;
}

void Led_Set(LedId led, uint32_t on)
{
    if (led >= LED_COUNT) {
        return;
    }
    GPIO_BSRR(LED_PORT) = on ? (1u << s_pin[led]) : (1u << (s_pin[led] + 16u));
}

uint32_t Led_Get(LedId led)
{
    if (led >= LED_COUNT) {
        return 0u;
    }
    return (GPIO_ODR(LED_PORT) >> s_pin[led]) & 1u;
}

void Led_Toggle(LedId led)
{
    Led_Set(led, !Led_Get(led));
}
