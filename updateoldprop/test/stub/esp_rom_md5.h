#include <openssl/md5.h>
typedef MD5_CTX md5_context_t;
#define esp_rom_md5_init(c) MD5_Init(c)
#define esp_rom_md5_update(c,d,l) MD5_Update(c,d,l)
#define esp_rom_md5_final(o,c) MD5_Final(o,c)
