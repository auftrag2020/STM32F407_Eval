/* Board LEDs (application layer): maps LED1..LED3 to GPIO pins. */
#include "Led.h"
#include "Gpio.h"

typedef struct {
    GpioPort port;
    uint8_t pin;
    uint8_t active_high; /* 1: pin high = LED on */
} LedCfg;

static const LedCfg s_led[LED_COUNT] = {
    [LED1] = { GPIO_PORT_A, 8u,  1u },
    [LED2] = { GPIO_PORT_A, 9u,  1u },
    [LED3] = { GPIO_PORT_A, 10u, 1u },
};

static uint32_t level_for(LedId led, uint32_t on)
{
    return (on ? 1u : 0u) ^ (s_led[led].active_high ? 0u : 1u);
}

void Led_Init(void)
{
    for (uint32_t i = 0; i < LED_COUNT; i++) {
        Gpio_InitOutput(s_led[i].port, s_led[i].pin, level_for((LedId)i, 0u));
    }
}

void Led_Set(LedId led, uint32_t on)
{
    if (led < LED_COUNT) {
        Gpio_Write(s_led[led].port, s_led[led].pin, level_for(led, on));
    }
}

void Led_Toggle(LedId led)
{
    if (led < LED_COUNT) {
        Gpio_Toggle(s_led[led].port, s_led[led].pin);
    }
}

uint32_t Led_Get(LedId led)
{
    if (led >= LED_COUNT) {
        return 0u;
    }
    return level_for(led, Gpio_ReadOutput(s_led[led].port, s_led[led].pin));
}
