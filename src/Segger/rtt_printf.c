/* printf / puts / putchar / snprintf / vsnprintf for this project.
 * printf, puts and putchar print over RTT (up-buffer 0).
 *
 * Use them as usual: #include <stdio.h>, then printf("x = %d\r\n", x);
 * On the PC the text appears in PuTTY (scripts/monitor.ps1), JLinkRTTViewer
 * or JLinkRTTLogger.
 *
 * Why our own: newlib's printf family pulls in malloc (and its FILE/stdout
 * machinery). This project has no heap (FreeRTOS static allocation), so these
 * definitions replace the newlib ones and the C library heap is never linked.
 *
 * Supported: %d %i %u %x %X %o %c %s %p %%, flags '-' '0' '+' ' ',
 * width and precision (number or '*'), length h hh l ll z t j.
 * Not supported: %f %e %g (no floats). printf output is cut at
 * PRINTF_BUF_SIZE - 1 characters per call. Safe from any task. */
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "rtt.h"

#define PRINTF_BUF_SIZE 128

typedef struct {
    char *buf;
    size_t size; /* capacity including the terminating NUL */
    size_t len;  /* characters produced so far (may exceed size) */
} out_t;

static void out_ch(out_t *o, char c)
{
    if (o->len + 1u < o->size)
        o->buf[o->len] = c;
    o->len++;
}

static void out_pad(out_t *o, char c, int n)
{
    while (n-- > 0)
        out_ch(o, c);
}

/* Print one converted field: [sign/prefix][zero pad][digits], space padded to width. */
static void out_field(out_t *o, const char *prefix, const char *digits, int ndigits,
                      int precision, int width, int left, int zero)
{
    int nprefix = (int)strlen(prefix);
    int nzero = (precision > ndigits) ? precision - ndigits : 0;
    int total = nprefix + nzero + ndigits;
    int pad = (width > total) ? width - total : 0;

    if (zero && !left && precision < 0) { /* '0' flag: pad with zeros after sign */
        nzero += pad;
        pad = 0;
    }
    if (!left)
        out_pad(o, ' ', pad);
    for (int i = 0; i < nprefix; i++)
        out_ch(o, prefix[i]);
    out_pad(o, '0', nzero);
    for (int i = 0; i < ndigits; i++)
        out_ch(o, digits[i]);
    if (left)
        out_pad(o, ' ', pad);
}

int vsnprintf(char *buf, size_t size, const char *fmt, va_list ap)
{
    out_t o = {buf, size, 0};

    while (*fmt) {
        if (*fmt != '%') {
            out_ch(&o, *fmt++);
            continue;
        }
        fmt++;

        /* Flags */
        int left = 0, zero = 0, plus = 0, space = 0;
        for (;; fmt++) {
            if (*fmt == '-') left = 1;
            else if (*fmt == '0') zero = 1;
            else if (*fmt == '+') plus = 1;
            else if (*fmt == ' ') space = 1;
            else break;
        }

        /* Width */
        int width = 0;
        if (*fmt == '*') {
            width = va_arg(ap, int);
            if (width < 0) { left = 1; width = -width; }
            fmt++;
        } else {
            while (*fmt >= '0' && *fmt <= '9')
                width = width * 10 + (*fmt++ - '0');
        }

        /* Precision */
        int precision = -1;
        if (*fmt == '.') {
            fmt++;
            precision = 0;
            if (*fmt == '*') {
                precision = va_arg(ap, int);
                fmt++;
            } else {
                while (*fmt >= '0' && *fmt <= '9')
                    precision = precision * 10 + (*fmt++ - '0');
            }
        }

        /* Length: 0 = int, 1 = long, 2 = long long, 3 = size_t/ptrdiff_t/intmax_t */
        int lng = 0;
        if (*fmt == 'h') { fmt++; if (*fmt == 'h') fmt++; }
        else if (*fmt == 'l') { fmt++; lng = 1; if (*fmt == 'l') { fmt++; lng = 2; } }
        else if (*fmt == 'z' || *fmt == 't') { fmt++; lng = 3; }
        else if (*fmt == 'j') { fmt++; lng = 2; }

        char conv = *fmt ? *fmt++ : '\0';
        char digits[24];
        int nd = 0;

        switch (conv) {
        case 'd':
        case 'i': {
            long long v = (lng == 2) ? va_arg(ap, long long)
                        : (lng == 1) ? va_arg(ap, long)
                        : (lng == 3) ? (long long)va_arg(ap, ptrdiff_t)
                                     : va_arg(ap, int);
            unsigned long long u = (v < 0) ? 0ull - (unsigned long long)v : (unsigned long long)v;
            do { digits[sizeof digits - 1 - nd++] = (char)('0' + u % 10u); u /= 10u; } while (u);
            if (precision == 0 && v == 0) nd = 0;
            const char *sign = (v < 0) ? "-" : plus ? "+" : space ? " " : "";
            out_field(&o, sign, &digits[sizeof digits - nd], nd, precision, width, left, zero);
            break;
        }
        case 'u':
        case 'x':
        case 'X':
        case 'o':
        case 'p': {
            unsigned long long u;
            const char *prefix = "";
            if (conv == 'p') {
                u = (uintptr_t)va_arg(ap, void *);
                prefix = "0x";
            } else {
                u = (lng == 2) ? va_arg(ap, unsigned long long)
                  : (lng == 1) ? va_arg(ap, unsigned long)
                  : (lng == 3) ? va_arg(ap, size_t)
                               : va_arg(ap, unsigned int);
            }
            unsigned base = (conv == 'o') ? 8u : (conv == 'u') ? 10u : 16u;
            const char *hex = (conv == 'X') ? "0123456789ABCDEF" : "0123456789abcdef";
            do { digits[sizeof digits - 1 - nd++] = hex[u % base]; u /= base; } while (u);
            if (precision == 0 && nd == 1 && digits[sizeof digits - 1] == '0' && conv != 'p') nd = 0;
            out_field(&o, prefix, &digits[sizeof digits - nd], nd, precision, width, left, zero);
            break;
        }
        case 'c': {
            char c = (char)va_arg(ap, int);
            out_field(&o, "", &c, 1, -1, width, left, 0);
            break;
        }
        case 's': {
            const char *s = va_arg(ap, const char *);
            if (!s) s = "(null)";
            int n = 0;
            while (s[n] && (precision < 0 || n < precision)) n++;
            out_field(&o, "", s, n, -1, width, left, 0);
            break;
        }
        case '%':
            out_ch(&o, '%');
            break;
        default: /* unknown conversion: print it as is */
            out_ch(&o, '%');
            if (conv) out_ch(&o, conv);
            break;
        }
    }

    if (size)
        buf[(o.len < size) ? o.len : size - 1u] = '\0';
    return (int)o.len;
}

int snprintf(char *buf, size_t size, const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(buf, size, fmt, ap);
    va_end(ap);
    return n;
}

int vprintf(const char *fmt, va_list ap)
{
    char buf[PRINTF_BUF_SIZE];
    int n = vsnprintf(buf, sizeof buf, fmt, ap);
    size_t len = ((size_t)n < sizeof buf) ? (size_t)n : sizeof buf - 1u;
    rtt_write(buf, len);
    return n;
}

int printf(const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    int n = vprintf(fmt, ap);
    va_end(ap);
    return n;
}

/* GCC turns printf("text\n") into puts("text") and printf("%c", c) into
 * putchar(c), so these must go to RTT too. puts adds "\r\n" for terminals. */
int puts(const char *s)
{
    rtt_write(s, strlen(s));
    rtt_write("\r\n", 2);
    return 1;
}

int putchar(int c)
{
    char ch = (char)c;
    rtt_write(&ch, 1);
    return (unsigned char)c;
}
