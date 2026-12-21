/* Tiny SEGGER-RTT-compatible output channel (up-buffer 0 only).
 * J-Link finds the control block in RAM by its "SEGGER RTT" ID string,
 * so JLinkRTTViewer / JLinkRTTClient / RTT Logger can read it directly. */
#ifndef RTT_H
#define RTT_H

#include <stddef.h>

void rtt_init(void);
void rtt_write(const char *data, size_t len);
void rtt_puts(const char *s);
void rtt_put_u32(unsigned long v);

#endif
