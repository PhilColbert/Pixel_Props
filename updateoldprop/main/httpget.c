#include <string.h>
#include <stdlib.h>
#include <ctype.h>
#include "httpget.h"

static int starts_with_nocase(const char *p, const char *end, const char *word)
{
    for (; *word; word++, p++) {
        if (p >= end || tolower((unsigned char)*p) != tolower((unsigned char)*word)) return 0;
    }
    return 1;
}

int http_parse_header(const char *buf, int len, int *status, long *content_length)
{
    const char *end = buf + len;
    const char *hdr_end = NULL;
    for (const char *p = buf; p + 3 < end; p++) {
        if (p[0] == '\r' && p[1] == '\n' && p[2] == '\r' && p[3] == '\n') { hdr_end = p; break; }
    }
    if (!hdr_end) return -1;

    *status = 0;
    *content_length = -1;
    // Status line: "HTTP/1.x 200 OK"
    if (starts_with_nocase(buf, hdr_end, "HTTP/")) {
        const char *sp = memchr(buf, ' ', hdr_end - buf);
        if (sp) *status = atoi(sp + 1);
    }
    // Header lines
    const char *line = memchr(buf, '\n', hdr_end - buf);
    while (line && line < hdr_end) {
        line++;
        if (starts_with_nocase(line, hdr_end, "Content-Length:")) {
            *content_length = strtol(line + 15, NULL, 10);
        }
        line = memchr(line, '\n', hdr_end - line);
    }
    return (int)(hdr_end - buf) + 4;
}
