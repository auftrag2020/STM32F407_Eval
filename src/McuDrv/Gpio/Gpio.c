/* GPIO driver for STM32F407, bare-metal registers, no HAL. */
#include "Gpio.h"

#define REG32(addr) (*(volatile uint32_t *)(addr))

/* RCC */
#define RCC_BASE        0x40023800u
#define RCC_AHB1ENR     REG32(RCC_BASE + 0x30) /* bit n: GPIO port n clock */

/* GPIO: port n lives at 0x40020000 + n * 0x400 (A=0, B=1, ... I=8). */
#define GPIO_BASE(n)    (0x40020000u + (uint32_t)(n) * 0x400u)
#define GPIO_MODER(n)   REG32(GPIO_BASE(n) + 0x00)
#define GPIO_OTYPER(n)  REG32(GPIO_BASE(n) + 0x04)
#define GPIO_ODR(n)     REG32(GPIO_BASE(n) + 0x14)
#define GPIO_BSRR(n)    REG32(GPIO_BASE(n) + 0x18) /* write 1: bit n sets, bit n+16 resets */

static int valid(GpioPort port, uint32_t pin)
{
    return (port < GPIO_PORT_COUNT) && (pin < 16u);
}

void Gpio_InitOutput(GpioPort port, uint32_t pin, uint32_t level)
{
    if (!valid(port, pin)) {
        return;
    }
    RCC_AHB1ENR |= (1u << port);
    (void)RCC_AHB1ENR; /* read back: wait for clock to come up */

    Gpio_Write(port, pin, level);             /* level first, so no glitch */
    GPIO_OTYPER(port) &= ~(1u << pin);        /* push-pull */
    uint32_t moder = GPIO_MODER(port);
    moder &= ~(3u << (pin * 2u));
    moder |= (1u << (pin * 2u));              /* general-purpose output */
    GPIO_MODER(port) = moder;
}

void Gpio_Write(GpioPort port, uint32_t pin, uint32_t level)
{
    if (!valid(port, pin)) {
        return;
    }
    GPIO_BSRR(port) = level ? (1u << pin) : (1u << (pin + 16u));
}

uint32_t Gpio_ReadOutput(GpioPort port, uint32_t pin)
{
    if (!valid(port, pin)) {
        return 0u;
    }
    return (GPIO_ODR(port) >> pin) & 1u;
}

void Gpio_Toggle(GpioPort port, uint32_t pin)
{
    Gpio_Write(port, pin, !Gpio_ReadOutput(port, pin));
}
