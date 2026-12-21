#ifndef LED_H
#define LED_H

#include <stdint.h>

/* LED pins: default is the SEGGER Cortex-M Trace Reference Board (LED0..2 on PA8..PA10, active high).
 * Override with -DLED_PORT=<n> -DLED_MASK=<bits> for another board. */
#ifndef LED_PORT
#define LED_PORT 0u /* GPIOA */
#endif
#ifndef LED_MASK
#define LED_MASK ((1u << 8) | (1u << 9) | (1u << 10))
#endif

extern volatile uint32_t g_blinks; /* LED toggles, readable via J-Link */

/* Enable the GPIO clock and configure the LED pins as outputs. */
void Led_Init(void);

/* Toggle all LEDs once and return the updated toggle count. */
uint32_t Led_Blink(void);

void hello_test(void);

#endif /* LED_H */
