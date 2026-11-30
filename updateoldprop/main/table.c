// Partition table helpers for updateoldprop.
#include <string.h>
#include "table.h"
#include "esp_rom_md5.h"

static uint32_t rd32(const uint8_t *p)
{
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void wr32(uint8_t *p, uint32_t v)
{
    p[0] = v; p[1] = v >> 8; p[2] = v >> 16; p[3] = v >> 24;
}

static void md5(const uint8_t *data, int len, uint8_t out[16])
{
    md5_context_t ctx;
    esp_rom_md5_init(&ctx);
    esp_rom_md5_update(&ctx, data, len);
    esp_rom_md5_final(out, &ctx);
}

bool pt_parse(const uint8_t *raw, pinfo_t *info)
{
    memset(info, 0, sizeof(*info));
    int i = 0;
    while (i < PT_MAX_ENTRIES && raw[i * PT_ENTRY] == 0xAA && raw[i * PT_ENTRY + 1] == 0x50) {
        i++;
    }
    info->count = i;
    if (i == 0) return false;
    if (i < PT_MAX_ENTRIES && raw[i * PT_ENTRY] == 0xEB && raw[i * PT_ENTRY + 1] == 0xEB) {
        uint8_t d[16];
        info->has_md5 = true;
        md5(raw, i * PT_ENTRY, d);
        info->md5_ok = memcmp(d, raw + i * PT_ENTRY + 16, 16) == 0;
        if (!info->md5_ok) return false;
    } else if (i < PT_MAX_ENTRIES && raw[i * PT_ENTRY] != 0xFF) {
        return false;   // something unexpected after the entries
    }
    return true;
}

void pt_get(const uint8_t *raw, int i, uint8_t *type, uint8_t *subtype,
            uint32_t *offset, uint32_t *size, uint32_t *flags, char *label)
{
    const uint8_t *e = raw + i * PT_ENTRY;
    *type = e[2];
    *subtype = e[3];
    *offset = rd32(e + 4);
    *size = rd32(e + 8);
    memcpy(label, e + 12, 16);
    label[16] = 0;
    *flags = rd32(e + 28);
}

bool pt_matches(const uint8_t *raw, const pinfo_t *info, const pdef_t *def, int n)
{
    if (info->count != n) return false;
    for (int i = 0; i < n; i++) {
        uint8_t t, st; uint32_t off, sz, fl; char lab[17];
        pt_get(raw, i, &t, &st, &off, &sz, &fl, lab);
        if (t != def[i].type || st != def[i].subtype || off != def[i].offset ||
            sz != def[i].size || fl != 0 || strcmp(lab, def[i].label) != 0) {
            return false;
        }
    }
    return true;
}

bool pt_build(const pdef_t *def, int n, bool with_md5, uint8_t *out)
{
    if (n + 1 > PT_MAX_ENTRIES) return false;
    memset(out, 0xFF, PT_LEN);
    for (int i = 0; i < n; i++) {
        uint8_t *e = out + i * PT_ENTRY;
        e[0] = 0xAA; e[1] = 0x50;
        e[2] = def[i].type;
        e[3] = def[i].subtype;
        wr32(e + 4, def[i].offset);
        wr32(e + 8, def[i].size);
        memset(e + 12, 0, 16);
        size_t l = strlen(def[i].label);
        memcpy(e + 12, def[i].label, l > 16 ? 16 : l);
        wr32(e + 28, 0);
    }
    if (with_md5) {
        uint8_t *e = out + n * PT_ENTRY;
        e[0] = 0xEB; e[1] = 0xEB;
        memset(e + 2, 0xFF, 14);
        md5(out, n * PT_ENTRY, e + 16);
    }
    return true;
}

bool pt_build_new(const uint8_t *old_raw, const pinfo_t *info,
                  const pdef_t *newdef, int n, uint8_t *out)
{
    if (info->count != n || n + 1 > PT_MAX_ENTRIES) return false;
    memset(out, 0xFF, PT_LEN);
    for (int i = 0; i < n; i++) {
        uint8_t t, st; uint32_t off, sz, fl; char lab[17];
        pt_get(old_raw, i, &t, &st, &off, &sz, &fl, lab);
        if (t != newdef[i].type || st != newdef[i].subtype || strcmp(lab, newdef[i].label) != 0) {
            return false;
        }
        memcpy(out + i * PT_ENTRY, old_raw + i * PT_ENTRY, PT_ENTRY);
        wr32(out + i * PT_ENTRY + 4, newdef[i].offset);
        wr32(out + i * PT_ENTRY + 8, newdef[i].size);
    }
    if (info->has_md5) {
        uint8_t *e = out + n * PT_ENTRY;
        e[0] = 0xEB; e[1] = 0xEB;
        memset(e + 2, 0xFF, 14);
        md5(out, n * PT_ENTRY, e + 16);
    }
    return true;
}
