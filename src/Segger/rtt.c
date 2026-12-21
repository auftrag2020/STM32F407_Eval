#include "rtt.h"
#include <stdint.h>
#include <string.h>

#define RTT_UP_SIZE   1024u
#define RTT_DOWN_SIZE 16u

typedef struct {
    const char *name;
    char *buffer;
    uint32_t size;
    volatile uint32_t wr_off;
    volatile uint32_t rd_off;
    uint32_t flags;
} rtt_ring_t;

/* Layout must match SEGGER_RTT_CB: 16-byte ID, counts, then up/down rings. */
typedef struct {
    char id[16];
    int32_t max_up;
    int32_t max_down;
    rtt_ring_t up[1];
    rtt_ring_t down[1];
} rtt_cb_t;

static char s_up_buf[RTT_UP_SIZE];
static char s_down_buf[RTT_DOWN_SIZE];

__attribute__((used, aligned(16))) rtt_cb_t _SEGGER_RTT;

/* Flags: 0 = skip data when full (never block the target). */
void rtt_init(void)
{
    _SEGGER_RTT.max_up = 1;
    _SEGGER_RTT.max_down = 1;
    _SEGGER_RTT.up[0] = (rtt_ring_t){"Terminal", s_up_buf, RTT_UP_SIZE, 0, 0, 0};
    _SEGGER_RTT.down[0] = (rtt_ring_t){"Terminal", s_down_buf, RTT_DOWN_SIZE, 0, 0, 0};

    /* Write the ID last, so the debugger never sees a half-built block.
     * Built at runtime so the ID string isn't also found in flash. */
    static const char id_tail[] = " RTT";
    memcpy(&_SEGGER_RTT.id[6], id_tail, sizeof id_tail);
    __asm volatile("dmb" ::: "memory");
    memcpy(_SEGGER_RTT.id, "SEGGER", 6);
}

/* Safe to call from any task or ISR: interrupts are masked (PRIMASK) for the
 * copy, so two writers never interleave. Restores the previous PRIMASK state. */
void rtt_write(const char *data, size_t len)
{
    uint32_t primask;
    __asm volatile("mrs %0, primask\n cpsid i" : "=r"(primask) :: "memory");

    rtt_ring_t *r = &_SEGGER_RTT.up[0];
    uint32_t wr = r->wr_off;
    while (len--) {
        uint32_t next = (wr + 1u == r->size) ? 0u : wr + 1u;
        if (next == r->rd_off)
            break; /* buffer full: drop the rest */
        r->buffer[wr] = *data++;
        wr = next;
    }
    __asm volatile("dmb" ::: "memory");
    r->wr_off = wr;

    __asm volatile("msr primask, %0" :: "r"(primask) : "memory");
}

void rtt_puts(const char *s)
{
    rtt_write(s, strlen(s));
}

void rtt_put_u32(unsigned long v)
{
    char tmp[11];
    int i = sizeof tmp;
    do {
        tmp[--i] = (char)('0' + v % 10u);
        v /= 10u;
    } while (v && i > 0);
    rtt_write(&tmp[i], sizeof tmp - (size_t)i);
}
