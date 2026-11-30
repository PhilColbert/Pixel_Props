#include <stdio.h>
#include <string.h>
#include "httpget.h"
static int t(const char *s, int es, long el, int eb){ int st; long cl; int b=http_parse_header(s,strlen(s),&st,&cl);
 int ok = (b==eb) && (eb<0 || (st==es && cl==el)); printf("%s b=%d st=%d cl=%ld\n", ok?"ok  ":"FAIL", b, eb<0?0:st, eb<0?0:cl); return !ok; }
int main(){ int f=0;
 const char *a="HTTP/1.1 200 OK\r\nDate: x\r\nContent-Length: 1791234\r\nContent-Type: application/octet-stream\r\n\r\n\xE9\x05";
 f+=t(a,200,1791234,(int)(strstr(a,"\r\n\r\n")-a)+4);
 f+=t("HTTP/1.1 404 Not Found\r\ncontent-length: 12\r\n\r\nnot found..",404,12,(int)strlen("HTTP/1.1 404 Not Found\r\ncontent-length: 12\r\n\r\n"));
 f+=t("HTTP/1.0 200 OK\r\nServer: x\r\n\r\n",200,-1,(int)strlen("HTTP/1.0 200 OK\r\nServer: x\r\n\r\n"));
 f+=t("HTTP/1.1 200 OK\r\nContent-Len",0,0,-1);
 printf(f?"FAIL\n":"ALL OK\n"); return f; }
