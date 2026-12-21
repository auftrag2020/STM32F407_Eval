#ifndef LED_H
#define LED_H

#include <stdint.h>

/* LED pins: default is the SEGGER Cortex-M Trace Reference Board, active high.
 *   LED1 = PA8, LED2 = PA9, LED3 = PA10   (silkscreen LED0..LED2)
 * Override with -DLED_PORT=<n> -DLED1_PIN=<pin> ... for another board. */
#ifndef LED_PORT
#define LED_PORT 0u /* GPIOA */
#endif
#ifndef LED1_PIN
#define LED1_PIN 8u
#endif
#ifndef LED2_PIN
#define LED2_PIN 9u
#endif
#ifndef LED3_PIN
#define LED3_PIN 10u
#endif

typedef enum {
    LED1,
    LED2,
    LED3,
    LED_COUNT
} LedId;

/* Enable the GPIO clock, configure the LED pins as outputs, all LEDs off. */
void Led_Init(void);

/* Switch one LED on (on != 0) or off. */
void Led_Set(LedId led, uint32_t on);

/* Invert one LED. */
void Led_Toggle(LedId led);

/* Current state of one LED: 1 = on, 0 = off. */
uint32_t Led_Get(LedId led);

/* All three functions write through BSRR and touch only their own pin, so
 * different LEDs may be driven from different tasks without a lock. */

#endif /* LED_H */
