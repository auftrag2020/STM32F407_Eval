#ifndef LED_H
#define LED_H

#include <stdint.h>

/* Board LEDs (application layer), on top of the Gpio driver.
 * SEGGER Cortex-M Trace Reference Board, active high:
 *   LED1 = PA8, LED2 = PA9, LED3 = PA10   (silkscreen LED0..LED2)
 * The pin table is in Led.c. */

typedef enum {
    LED1,
    LED2,
    LED3,
    LED_COUNT
} LedId;

/* Configure all LED pins as outputs, all LEDs off. */
void Led_Init(void);

/* Switch one LED on (on != 0) or off. */
void Led_Set(LedId led, uint32_t on);

/* Invert one LED. */
void Led_Toggle(LedId led);

/* 1 = on, 0 = off. */
uint32_t Led_Get(LedId led);

#endif /* LED_H */
