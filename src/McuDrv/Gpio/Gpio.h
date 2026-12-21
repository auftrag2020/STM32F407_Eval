#ifndef GPIO_H
#define GPIO_H

#include <stdint.h>

/* GPIO driver for STM32F407, bare-metal registers, no HAL.
 * Knows ports and pins only; what a pin is used for (LED, ...) is up to the caller. */

typedef enum {
    GPIO_PORT_A,
    GPIO_PORT_B,
    GPIO_PORT_C,
    GPIO_PORT_D,
    GPIO_PORT_E,
    GPIO_PORT_F,
    GPIO_PORT_G,
    GPIO_PORT_H,
    GPIO_PORT_I,
    GPIO_PORT_COUNT
} GpioPort;

/* Enable the port clock and make one pin (0..15) a push-pull output,
 * driven to `level` (0 or 1) before the output is switched on. */
void Gpio_InitOutput(GpioPort port, uint32_t pin, uint32_t level);

/* Drive an output pin high (level != 0) or low. */
void Gpio_Write(GpioPort port, uint32_t pin, uint32_t level);

/* Invert an output pin. */
void Gpio_Toggle(GpioPort port, uint32_t pin);

/* Level the pin is driven to: 1 = high, 0 = low. */
uint32_t Gpio_ReadOutput(GpioPort port, uint32_t pin);

/* Writes go through BSRR and touch only their own pin, so different pins may
 * be driven from different tasks without a lock. Toggling the *same* pin from
 * two tasks still needs one owner. */

#endif /* GPIO_H */
