// Partition table helpers for updateoldprop.
// Pure C (no ESP-IDF calls except the ROM MD5), so it can be tested on a PC.
#pragma once
#include <stdint.h>
#include <stdbool.h>

#define PT_ADDR        0x8000   // where the partition table lives in flash
#define PT_LEN         0xC00    // size of the table area
#define PT_ENTRY       32       // bytes per entry
#define PT_MAX_ENTRIES (PT_LEN / PT_ENTRY)

typedef struct {
    uint8_t     type;
    uint8_t     subtype;
    uint32_t    offset;
    uint32_t    size;
    const char *label;
} pdef_t;

typedef struct {
    int  count;    // number of normal entries
    bool has_md5;  // table ends with an MD5 entry
    bool md5_ok;   // that MD5 is correct
} pinfo_t;

// Read the raw table. Returns false if it is not a valid-looking table.
bool pt_parse(const uint8_t *raw, pinfo_t *info);

// Fill one entry (label must hold 17 bytes).
void pt_get(const uint8_t *raw, int i, uint8_t *type, uint8_t *subtype,
            uint32_t *offset, uint32_t *size, uint32_t *flags, char *label);

// True if the raw table is exactly the given list (and all flags are 0).
bool pt_matches(const uint8_t *raw, const pinfo_t *info, const pdef_t *def, int n);

// Build a table from scratch from the list (as gen_esp32part.py would),
// with or without the MD5 entry. Returns false if the list is too long.
bool pt_build(const pdef_t *def, int n, bool with_md5, uint8_t *out);

// Build the new table from the old one: same entries, same order, same
// labels/types, only offsets and sizes changed. MD5 is added only if the
// old table had one. Returns false if the entry lists don't line up.
bool pt_build_new(const uint8_t *old_raw, const pinfo_t *info,
                  const pdef_t *newdef, int n, uint8_t *out);
