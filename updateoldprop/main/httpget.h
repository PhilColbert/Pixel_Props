// Tiny HTTP reply header parser for updateoldprop (pure C, tested on a PC).
#pragma once

// Looks for the end of the HTTP headers in buf[0..len).
// Returns the offset where the body starts, or -1 if the headers aren't
// complete yet. Sets *status (e.g. 200) and *content_length (-1 if not given).
int http_parse_header(const char *buf, int len, int *status, long *content_length);
