// updateoldprop - Wi-Fi updater for Pixel Props.
//
// Lives permanently in its own small "factory" slot. Every firmware update goes
// through it: the main firmware restarts into the updater, which downloads
// /downloads/pixel_props.bin into the firmware slot (ota_0) and starts it.
//
// Layout it uses (4MB; 8/16MB only have bigger storage):
//   0x10000  factory  576K   this updater
//   0xA0000  ota_0   1792K   main firmware
//   0x260000 storage 1664K   patterns
//
// On a prop with any other layout (old props fetch it as hoopfx.bin) it
// converts the prop once: checks everything, copies itself to 0x10000, writes
// the new table, clears storage, then restarts as the updater.
//
// Steps:
//   Other table               : check, move out of the way if needed, copy self
//                               to 0x10000, write table, clear storage, restart
//   New table, not in factory : copy self to factory, start it, restart
//   New table, in factory     : after power-on with good firmware -> start it;
//                               otherwise download the firmware into ota_0,
//                               start it (back to the old firmware after 10
//                               failed tries if it is still intact)
//
// Nothing is changed until the checks pass. If the checks fail and the old
// firmware is still in the other slot, it goes back to the old firmware.

#include <string.h>
#include <stddef.h>
#include <stdio.h>
#include <stdarg.h> // 2.7
#include <errno.h> // 2.7
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "freertos/event_groups.h"
#include "esp_log.h"
#include "esp_system.h"
#include "esp_err.h"
#include "esp_flash.h"
#include "esp_partition.h"
#include "esp_ota_ops.h"
#include "esp_app_desc.h"
#include "esp_image_format.h"
#include "esp_flash_encrypt.h"
#include "esp_wifi.h"
#include "esp_event.h"
#include "esp_netif.h"
#include "nvs_flash.h"
#include "nvs.h"
#include "lwip/sockets.h"
#include "lwip/netdb.h" // 2.7 getaddrinfo
#include "httpget.h"
#include "esp_attr.h"
#include "esp_rom_crc.h"
#include "driver/gpio.h"
#include "soc/soc.h"
#include "soc/gpio_reg.h"
#include "table.h"

static const char *TAG = "updateoldprop";

// ---- Settings ------------------------------------------------------------

#define UPDATER_NAME   "updateoldprop"           // must match project() in CMakeLists.txt
#define SERVER_HOST    "www.pixelprops.co.uk"    // 2.7 looked up by name (was www.ledhoop.co.uk at the fixed address 37.128.187.9)
#define PP_PATH        "/downloads/pixel_props.bin"   // main firmware (old props fetch hoopfx.bin = this updater)

// Refuse the firmware if its header says a bigger flash than the chip has
// (only matters if it is built with CONFIG_SPI_FLASH_SIZE_OVERRIDE)
// (a newer ESP-IDF app can stop at start-up when that happens).
#define CHECK_PP_FLASH_HEADER 1

#define WIFI_TIMEOUT_MS  30000
#define RETRY_DELAY_MS   5000     // wait before trying again

// ---- Layouts -------------------------------------------------------------

// New layouts. nvs/otadata/phy, the updater slot and the firmware slot are
// the same in all of them (4MB is default.csv); storage takes the rest.
#define N_ENTRIES 6

static const pdef_t TABLE_4MB[N_ENTRIES] = {
    {0x01, 0x02, 0x009000, 0x004000, "nvs"},
    {0x01, 0x00, 0x00D000, 0x002000, "otadata"},
    {0x01, 0x01, 0x00F000, 0x001000, "phy_init"},
    {0x00, 0x00, 0x010000, 0x090000, "factory"},   // 576K  updater
    {0x00, 0x10, 0x0A0000, 0x1C0000, "ota_0"},     // 1792K firmware
    {0x01, 0x82, 0x260000, 0x1A0000, "storage"},   // 1664K
};

static const pdef_t TABLE_8MB[N_ENTRIES] = {
    {0x01, 0x02, 0x009000, 0x004000, "nvs"},
    {0x01, 0x00, 0x00D000, 0x002000, "otadata"},
    {0x01, 0x01, 0x00F000, 0x001000, "phy_init"},
    {0x00, 0x00, 0x010000, 0x090000, "factory"},   // 576K  updater
    {0x00, 0x10, 0x0A0000, 0x1C0000, "ota_0"},     // 1792K firmware
    {0x01, 0x82, 0x260000, 0x5A0000, "storage"},   // 5760K
};

static const pdef_t TABLE_16MB[N_ENTRIES] = {
    {0x01, 0x02, 0x009000, 0x004000, "nvs"},
    {0x01, 0x00, 0x00D000, 0x002000, "otadata"},
    {0x01, 0x01, 0x00F000, 0x001000, "phy_init"},
    {0x00, 0x00, 0x010000, 0x090000, "factory"},   // 576K  updater
    {0x00, 0x10, 0x0A0000, 0x1C0000, "ota_0"},     // 1792K firmware
    {0x01, 0x82, 0x260000, 0xDA0000, "storage"},   // 13952K
};

typedef struct {
    uint32_t      flash_size;
    const pdef_t *table;
} layout_t;

static const layout_t LAYOUTS[] = {   // biggest first
    { 0x1000000, TABLE_16MB },
    { 0x0800000, TABLE_8MB  },
    { 0x0400000, TABLE_4MB  },
};

static const layout_t *s_layout;   // chosen from the real flash size

#define UPD_ADDR       0x010000   // updater (factory) slot
#define UPD_SLOT       0x090000
#define FW_SLOT        0x1C0000   // firmware (ota_0) slot
#define MAX_FW_TRIES   10         // then go back to the old firmware if it is intact
#define NEW_OTADATA    0x00D000

// Wi-Fi details kept in RTC memory across restarts, in case the old table had
// NVS somewhere else and the saved settings can't be read with the new table.
typedef struct {
    uint32_t magic;
    char     ssid[33];
    char     pass[65];
    uint32_t crc;
} rtc_wifi_t;
#define RTC_WIFI_MAGIC 0x57494649
static RTC_NOINIT_ATTR rtc_wifi_t s_rtc_wifi;

static uint32_t rtc_wifi_crc(void)
{
    return esp_rom_crc32_le(0, (const uint8_t *)&s_rtc_wifi, offsetof(rtc_wifi_t, crc));
}

static uint8_t s_table[PT_LEN];
static uint8_t s_buf[4096];

// ---- LED progress ----------------------------------------------------------
// Same APA102 strips and pins as the main firmware. The LED count and prop
// type come from the saved settings (osHoop: number_leds, prop_type).
//   blue (first LED)   updater running / checking
//   orange (all 10)    changing flash - don't switch off // 2.7
//   green bar (0-10)   downloading the firmware // 2.7
//   white flash (10)   finished, starting the firmware // 2.7
//   red (first 3)      problem, will try again
//   red flash x3 (10)  nothing changed, going back to the old firmware // 2.7
//   Only the first 10 LEDs of the first strip are used, at half brightness (saves power) // 2.7

#define LED_DATA_1   4
#define LED_CLOCK_1  12
#define LED_DATA_2   25     // spokes 2 and 3: prop types f and d only
#define LED_CLOCK_2  27
#define LED_DATA_3   21
#define LED_CLOCK_3  23
#define LED_BRIGHT   1      // APA102 global brightness 0-31 (half of the old 2, to save power) // 2.7
#define LED_SHOW     7      // the display uses the first 7 LEDs of the first strip only // 2.7
#define LED_GREENS   5      // LEDs 2-6: green progress (LEDs 1 and 7 are red) // 2.7
#define LED_DIAG     1      // 1 = print on the serial monitor how many LEDs are lit and why, 0 = off // 2.7
#define LED_USE      1      // 1 = 7-LED display (red, 5 green progress, red), 0 = switch all LEDs off at start-up and leave them off // 2.7

// LED 8 pulses from off to medium purple and back, every 2 seconds, for as long as the updater runs. // 2.7.050
// Drawn from the updater's own waits and download loop, so if it stops, it is waiting for something. // 2.7.050
#define LED_PULSE       8     // which LED, counted from 1; not shown if the prop has fewer // 2.7.050
#define LED_PULSE_LEVEL 128   // brightest: half of 255, at LED_PULSE_BRIGHT // 2.7.050
#define LED_PULSE_BRIGHT 31   // this LED's own APA102 brightness, the same as the main firmware's // 2.7.050
#define LED_PULSE_MS    2000  // 2.7.050

static int  s_led_n = 0;
static int  s_led_strips = 0;
static const uint8_t LED_PINS[3][2] = {
    {LED_DATA_1, LED_CLOCK_1}, {LED_DATA_2, LED_CLOCK_2}, {LED_DATA_3, LED_CLOCK_3}
};

static void led_byte(uint32_t dm, uint32_t cm, uint8_t b)
{
    for (uint8_t bit = 0x80; bit; bit >>= 1) {
        REG_WRITE((b & bit) ? GPIO_OUT_W1TS_REG : GPIO_OUT_W1TC_REG, dm);
        REG_WRITE(GPIO_OUT_W1TS_REG, cm);
        __asm__ __volatile__("nop; nop; nop; nop;");
        REG_WRITE(GPIO_OUT_W1TC_REG, cm);
    }
}

// First 'lit' LEDs in r,g,b, the rest off. Same on every strip.
static void led_bar(int lit, uint8_t r, uint8_t g, uint8_t b)
{
    for (int s = 0; s < s_led_strips; s++) {
        uint32_t dm = 1UL << LED_PINS[s][0], cm = 1UL << LED_PINS[s][1];
        for (int i = 0; i < 4; i++) led_byte(dm, cm, 0x00);
        for (int i = 0; i < s_led_n; i++) {
            bool on = s == 0 && i < lit && i < LED_SHOW;   // 2.7
            led_byte(dm, cm, 0xE0 | LED_BRIGHT);
            led_byte(dm, cm, on ? b : 0);
            led_byte(dm, cm, on ? g : 0);
            led_byte(dm, cm, on ? r : 0);
        }
        for (int i = 0; i < 4 + (s_led_n + 15) / 16; i++) led_byte(dm, cm, 0x00);
    }
}

// Diagnostic: say on the serial monitor what the LEDs show and why. // 2.7
// Updater display: LED 1 red, LEDs 2-6 green progress, LED 7 red, every other LED // 2.7
// on every strip off. 'filled' greens are lit; with 'blink' the next green is lit too // 2.7
// (it blinks while data is arriving). // 2.7
static int  s_filled = 0;      // what led_frame() last drew // 2.7.050
static bool s_blink = false;   // 2.7.050
static void led_one(uint32_t dm, uint32_t cm, int i, int filled, bool blink) // LED i of the first strip // 2.7.050
{ // 2.7.050
    uint8_t r = 0, g = 0, b = 0, bright = LED_BRIGHT; // 2.7.050
    if (i == 0 || i == LED_SHOW - 1) r = 255; // 2.7.050
    else if (i < LED_SHOW && (i - 1 < filled || (blink && i - 1 == filled))) g = 255; // 2.7.050
    else if (i == LED_PULSE - 1) { // 2.7.050
        uint32_t x = (xTaskGetTickCount() * portTICK_PERIOD_MS) % LED_PULSE_MS, half = LED_PULSE_MS / 2; // 2.7.050
        if (x > half) x = LED_PULSE_MS - x; // 2.7.050
        r = b = (uint8_t)(x * x * LED_PULSE_LEVEL / (half * half));   // squared: looks even to the eye // 2.7.050
        bright = LED_PULSE_BRIGHT; // 2.7.050
    } // 2.7.050
    led_byte(dm, cm, 0xE0 | bright); // 2.7.050
    led_byte(dm, cm, b); // 2.7.050
    led_byte(dm, cm, g); // 2.7.050
    led_byte(dm, cm, r); // 2.7.050
} // 2.7.050
// Redraws the first 8 LEDs only (well under 1 ms); the rest keep what they show. Call often. // 2.7.050
static void led_pulse(void) // 2.7.050
{ // 2.7.050
    static TickType_t last = 0; // 2.7.050
    if (!s_led_strips || s_led_n < LED_PULSE || xTaskGetTickCount() - last < pdMS_TO_TICKS(40)) return; // 2.7.050
    last = xTaskGetTickCount(); // 2.7.050
    uint32_t dm = 1UL << LED_PINS[0][0], cm = 1UL << LED_PINS[0][1]; // 2.7.050
    for (int i = 0; i < 4; i++) led_byte(dm, cm, 0x00); // 2.7.050
    for (int i = 0; i < LED_PULSE; i++) led_one(dm, cm, i, s_filled, s_blink); // 2.7.050
    for (int i = 0; i < 5; i++) led_byte(dm, cm, 0x00); // 2.7.050
} // 2.7.050
static void led_frame(int filled, bool blink) // 2.7
{ // 2.7
    s_filled = filled; s_blink = blink; // 2.7.050
    for (int s = 0; s < s_led_strips; s++) { // 2.7
        uint32_t dm = 1UL << LED_PINS[s][0], cm = 1UL << LED_PINS[s][1]; // 2.7
        for (int i = 0; i < 4; i++) led_byte(dm, cm, 0x00); // 2.7
        for (int i = 0; i < s_led_n; i++) { // 2.7
            if (s == 0) { led_one(dm, cm, i, filled, blink); continue; } // was worked out here // 2.7.050
            led_byte(dm, cm, 0xE0 | LED_BRIGHT); // 2.7
            led_byte(dm, cm, 0); // 2.7
            led_byte(dm, cm, 0); // 2.7
            led_byte(dm, cm, 0); // 2.7
        } // 2.7
        for (int i = 0; i < 4 + (s_led_n + 15) / 16; i++) led_byte(dm, cm, 0x00); // 2.7
    } // 2.7
} // 2.7

// Diagnostic: say on the serial monitor what the LEDs show and why. filled < 0 = all off. // 2.7
static void led_diag(int filled, const char *fmt, ...) // 2.7
{ // 2.7
#if LED_DIAG // 2.7
    char what[64]; // 2.7
    va_list ap; // 2.7
    va_start(ap, fmt); // 2.7
    vsnprintf(what, sizeof(what), fmt, ap); // 2.7
    va_end(ap); // 2.7
    if (!s_led_strips) { ESP_LOGI(TAG, "LEDs: not used - %s", what); return; } // 2.7
    if (filled < 0) { ESP_LOGI(TAG, "LEDs: all off - %s", what); return; } // 2.7
    ESP_LOGI(TAG, "LEDs: red, %d of %d green, red (brightness %d/31), all others off - %s", // 2.7
             filled, LED_GREENS, LED_BRIGHT, what); // 2.7
#else // 2.7
    (void)filled; (void)fmt; // 2.7
#endif // 2.7
} // 2.7

static void led_off(void) { if (s_led_strips) led_bar(0, 0, 0, 0); }

static void led_init(void)
{
    int32_t n = 288;          // same default as the main firmware
    char type[8] = "h";
    nvs_handle_t h;
    if (nvs_open("osHoop", NVS_READONLY, &h) == ESP_OK) {
        nvs_get_i32(h, "number_leds", &n);
        size_t l = sizeof(type);
        if (nvs_get_str(h, "prop_type", type, &l) != ESP_OK) strcpy(type, "h");
        nvs_close(h);
    }
    if (n < 1 || n > 1000) n = 288;
    s_led_n = n;
    s_led_strips = (type[0] == 'f' || type[0] == 'd') ? 3 : 1;
    for (int s = 0; s < s_led_strips; s++) {
        for (int p = 0; p < 2; p++) {
            gpio_reset_pin(LED_PINS[s][p]);
            gpio_set_direction(LED_PINS[s][p], GPIO_MODE_OUTPUT);
            gpio_set_level(LED_PINS[s][p], 0);
        }
    }
    ESP_LOGI(TAG, "LEDs: %d per strip, %d strip(s), prop type %s", s_led_n, s_led_strips, type);
#if LED_USE // 2.7
    led_frame(0, false);      // the two reds, every other LED off // 2.7
    led_diag(0, "updater running / checking"); // 2.7
#else // 2.7
    led_bar(0, 0, 0, 0);      // switch every LED on every strip off, once // 2.7
    ESP_LOGI(TAG, "LEDs: all switched off once, then not used (LED_USE is 0)"); // 2.7
    s_led_strips = 0;         // nothing more is sent to the LEDs // 2.7
#endif // 2.7
}

static void wait_ms(int ms);   // further down // 2.7.050
static void led_flash(int times, uint8_t r, uint8_t g, uint8_t b)
{
    (void)r; (void)g; (void)b;   // the 7-LED display shows only the two reds here // 2.7
    if (s_led_strips) led_frame(0, false); // 2.7
    led_diag(0, "%s (was %d flashes)", (r && g && b) ? "done, starting the firmware" : "going back to the old firmware", times); // 2.7
    for (int i = 0; i < times; i++) {
        // display stays as it is; same timing as before // 2.7
        wait_ms(300); // was vTaskDelay: the same wait, with LED 8 pulsing // 2.7.050
        wait_ms(300); // 2.7.050
    }
}

static void led_problem(void) { if (s_led_strips) { led_frame(0, false); led_diag(0, "problem, will try again"); } } // 2.7
static void led_busy(void)    { if (s_led_strips) { led_frame(0, false); led_diag(0, "changing flash, don't switch off"); } } // 2.7

// ---- Small helpers -------------------------------------------------------

static void wait_ms(int ms)   // the same wait as before, in 40 ms pieces with LED 8 pulsing // 2.7.050
{ // 2.7.050
    TickType_t left = pdMS_TO_TICKS(ms); // 2.7.050
    do { // 2.7.050
        led_pulse(); // 2.7.050
        TickType_t n = left < pdMS_TO_TICKS(40) ? left : pdMS_TO_TICKS(40); // 2.7.050
        vTaskDelay(n); // 2.7.050
        left -= n; // 2.7.050
    } while (left > 0); // 2.7.050
} // 2.7.050

static void restart_now(const char *why)
{
    ESP_LOGI(TAG, "Restarting: %s", why);
    wait_ms(500);
    led_off();
    led_diag(-1, "restarting (%s)", why); // 2.7
    esp_restart();
}

static void print_table(const uint8_t *raw, const pinfo_t *info)
{
    ESP_LOGI(TAG, "Partition table in flash (%d entries, md5 %s):", info->count,
             info->has_md5 ? (info->md5_ok ? "ok" : "BAD") : "none");
    for (int i = 0; i < info->count; i++) {
        uint8_t t, st; uint32_t off, sz, fl; char lab[17];
        pt_get(raw, i, &t, &st, &off, &sz, &fl, lab);
        ESP_LOGI(TAG, "  %-10s type %02x sub %02x  0x%06lx  0x%06lx (%luK) flags %lx",
                 lab, t, st, (unsigned long)off, (unsigned long)sz,
                 (unsigned long)(sz / 1024), (unsigned long)fl);
    }
}

// Check the app image at a flash address. Returns its length, or 0 if not valid.
static uint32_t image_len_at(uint32_t addr, uint32_t max_size)
{
    esp_partition_pos_t pos = { .offset = addr, .size = max_size };
    esp_image_metadata_t md;
    memset(&md, 0, sizeof(md));
    if (esp_image_verify(ESP_IMAGE_VERIFY_SILENT, &pos, &md) != ESP_OK) return 0;
    return md.image_len;
}

// Read the app description of the image at a flash address.
static bool app_desc_at(uint32_t addr, esp_app_desc_t *d)
{
    uint32_t at = addr + sizeof(esp_image_header_t) + sizeof(esp_image_segment_header_t);
    if (esp_flash_read(NULL, d, at, sizeof(*d)) != ESP_OK) return false;
    return d->magic_word == ESP_APP_DESC_MAGIC_WORD;
}

// True if a valid copy of this updater is at that address.
static bool updater_at(uint32_t addr, uint32_t max_size)
{
    esp_app_desc_t d;
    if (image_len_at(addr, max_size) == 0) return false;
    if (!app_desc_at(addr, &d)) return false;
    return strncmp(d.project_name, UPDATER_NAME, sizeof(d.project_name)) == 0;
}

// Copy this running image to another flash address and check the copy.
static bool copy_self_to(uint32_t dst, uint32_t dst_max)
{
    const esp_partition_t *run = esp_ota_get_running_partition();
    uint32_t len = image_len_at(run->address, run->size);
    if (len == 0) { ESP_LOGE(TAG, "Can't read own image"); return false; }
    if (len > dst_max) { ESP_LOGE(TAG, "Own image %lu too big for 0x%lx", (unsigned long)len, (unsigned long)dst_max); return false; }

    uint32_t elen = (len + 0xFFF) & ~0xFFFu;
    // Never overwrite the running image, the bootloader or the table.
    if (dst < 0x10000 || dst + elen > 0x400000 ||
        (dst < run->address + run->size && dst + elen > run->address)) {
        ESP_LOGE(TAG, "Copy target 0x%lx overlaps running image, stopping", (unsigned long)dst);
        return false;
    }

    led_busy();
    ESP_LOGI(TAG, "Copying self (%lu bytes) from 0x%lx to 0x%lx",
             (unsigned long)len, (unsigned long)run->address, (unsigned long)dst);
    for (uint32_t off = 0; off < elen; off += 0x10000) {
        uint32_t n = (elen - off > 0x10000) ? 0x10000 : elen - off;
        if (esp_flash_erase_region(NULL, dst + off, n) != ESP_OK) { ESP_LOGE(TAG, "Erase failed"); return false; }
        wait_ms(1);
    }
    for (uint32_t off = 0; off < len; off += sizeof(s_buf)) {
        uint32_t n = (len - off > sizeof(s_buf)) ? sizeof(s_buf) : len - off;
        if (esp_flash_read(NULL, s_buf, run->address + off, n) != ESP_OK ||
            esp_flash_write(NULL, s_buf, dst + off, n) != ESP_OK) {
            ESP_LOGE(TAG, "Copy failed at %lu", (unsigned long)off);
            return false;
        }
    }
    if (!updater_at(dst, dst_max)) { ESP_LOGE(TAG, "Copy did not verify"); return false; }
    ESP_LOGI(TAG, "Copy verified");
    return true;
}

// ---- Wi-Fi ---------------------------------------------------------------

static EventGroupHandle_t s_wifi_ev;
#define WIFI_GOT_IP BIT0
static bool s_wifi_started = false;

static void wifi_event(void *arg, esp_event_base_t base, int32_t id, void *data)
{
    if (base == WIFI_EVENT && id == WIFI_EVENT_STA_START) {
        esp_wifi_connect();
    } else if (base == WIFI_EVENT && id == WIFI_EVENT_STA_DISCONNECTED) {
        xEventGroupClearBits(s_wifi_ev, WIFI_GOT_IP);
        esp_wifi_connect();
    } else if (base == IP_EVENT && id == IP_EVENT_STA_GOT_IP) {
        xEventGroupSetBits(s_wifi_ev, WIFI_GOT_IP);
    }
}

// Read the Wi-Fi name and password the main firmware saved (Preferences "osHoop").
static bool read_wifi_details(char *ssid, size_t ssid_len, char *pass, size_t pass_len)
{
    nvs_handle_t h;
    if (nvs_open("osHoop", NVS_READONLY, &h) == ESP_OK) {
        size_t l1 = ssid_len, l2 = pass_len;
        esp_err_t e1 = nvs_get_str(h, "wifiname", ssid, &l1);
        esp_err_t e2 = nvs_get_str(h, "wifipasswd", pass, &l2);
        nvs_close(h);
        if (e1 == ESP_OK && ssid[0] != 0) {
            if (e2 != ESP_OK) pass[0] = 0;
            // Keep a copy in RTC memory for after the table change.
            memset(&s_rtc_wifi, 0, sizeof(s_rtc_wifi));
            s_rtc_wifi.magic = RTC_WIFI_MAGIC;
            strncpy(s_rtc_wifi.ssid, ssid, sizeof(s_rtc_wifi.ssid) - 1);
            strncpy(s_rtc_wifi.pass, pass, sizeof(s_rtc_wifi.pass) - 1);
            s_rtc_wifi.crc = rtc_wifi_crc();
            return true;
        }
    }
    if (s_rtc_wifi.magic == RTC_WIFI_MAGIC && s_rtc_wifi.crc == rtc_wifi_crc() && s_rtc_wifi.ssid[0]) {
        ESP_LOGW(TAG, "Saved settings not readable, using Wi-Fi details kept from before the restart");
        strncpy(ssid, s_rtc_wifi.ssid, ssid_len - 1); ssid[ssid_len - 1] = 0;
        strncpy(pass, s_rtc_wifi.pass, pass_len - 1); pass[pass_len - 1] = 0;
        return true;
    }
    ESP_LOGE(TAG, "No saved Wi-Fi details");
    return false;
}

static bool wifi_up(void)
{
    if (!s_wifi_started) {
        char ssid[33] = {0}, pass[65] = {0};
        if (!read_wifi_details(ssid, sizeof(ssid), pass, sizeof(pass))) return false;
        ESP_LOGI(TAG, "Wi-Fi: %s", ssid);

        s_wifi_ev = xEventGroupCreate();
        ESP_ERROR_CHECK(esp_netif_init());
        ESP_ERROR_CHECK(esp_event_loop_create_default());
        esp_netif_create_default_wifi_sta();
        wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
        ESP_ERROR_CHECK(esp_wifi_init(&cfg));
        ESP_ERROR_CHECK(esp_wifi_set_storage(WIFI_STORAGE_RAM));   // don't write Wi-Fi settings to NVS
        esp_event_handler_register(WIFI_EVENT, ESP_EVENT_ANY_ID, wifi_event, NULL);
        esp_event_handler_register(IP_EVENT, IP_EVENT_STA_GOT_IP, wifi_event, NULL);

        wifi_config_t wc;
        memset(&wc, 0, sizeof(wc));
        strncpy((char *)wc.sta.ssid, ssid, sizeof(wc.sta.ssid));
        strncpy((char *)wc.sta.password, pass, sizeof(wc.sta.password));
        wc.sta.threshold.authmode = WIFI_AUTH_OPEN;
        ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
        ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wc));
        ESP_ERROR_CHECK(esp_wifi_start());
        s_wifi_started = true;
    }
    EventBits_t b; // 2.7.050
    TickType_t t0 = xTaskGetTickCount(); // 2.7.050
    do {   // the same wait as before, in 40 ms pieces with LED 8 pulsing // 2.7.050
        led_pulse(); // 2.7.050
        b = xEventGroupWaitBits(s_wifi_ev, WIFI_GOT_IP, pdFALSE, pdTRUE, pdMS_TO_TICKS(40)); // 2.7.050
    } while (!(b & WIFI_GOT_IP) && xTaskGetTickCount() - t0 < pdMS_TO_TICKS(WIFI_TIMEOUT_MS)); // 2.7.050
    if (!(b & WIFI_GOT_IP)) { ESP_LOGE(TAG, "Wi-Fi did not connect"); return false; }
    ESP_LOGI(TAG, "Wi-Fi connected");
    return true;
}

// ---- Firmware checks -----------------------------------------------------

// Check the start of a firmware image: right chip, flash size, and not this updater.
static bool pp_header_ok(const uint8_t *p, int len)
{
    const int need = sizeof(esp_image_header_t) + sizeof(esp_image_segment_header_t) + sizeof(esp_app_desc_t);
    if (len < need) { ESP_LOGE(TAG, "Firmware too short"); return false; }
    const esp_image_header_t *h = (const esp_image_header_t *)p;
    if (h->magic != ESP_IMAGE_HEADER_MAGIC) { ESP_LOGE(TAG, "Firmware is not an ESP32 app"); return false; }
    if (h->chip_id != ESP_CHIP_ID_ESP32) { ESP_LOGE(TAG, "Firmware is for another chip (%d)", h->chip_id); return false; }

    const esp_app_desc_t *d = (const esp_app_desc_t *)(p + sizeof(esp_image_header_t) + sizeof(esp_image_segment_header_t));
    if (d->magic_word != ESP_APP_DESC_MAGIC_WORD) { ESP_LOGE(TAG, "Firmware has no app description"); return false; }
    if (strncmp(d->project_name, UPDATER_NAME, sizeof(d->project_name)) == 0) {
        ESP_LOGE(TAG, "Firmware on the server is this updater, not the main firmware");
        return false;
    }
    ESP_LOGI(TAG, "Firmware: project %.32s, version %.32s, IDF %.32s", d->project_name, d->version, d->idf_ver);

    uint32_t phys = 0;
    esp_flash_get_physical_size(NULL, &phys);
    uint32_t hdr_size = (1024u * 1024u) << h->spi_size;
    ESP_LOGI(TAG, "Firmware header flash size %luMB, chip %luMB",
             (unsigned long)(hdr_size >> 20), (unsigned long)(phys >> 20));
#if CHECK_PP_FLASH_HEADER
    if (hdr_size > phys) {
        ESP_LOGE(TAG, "Firmware is built for a bigger flash than this chip - not installing");
        return false;
    }
#endif
    return true;
}

// Plain HTTP over a socket (like the main firmware) - no HTTP library, which
// keeps the updater small.
#define HTTP_HDR_MAX 2048
typedef struct {
    int     sock;
    uint8_t pending[HTTP_HDR_MAX];   // body bytes that came in with the headers (can be all but the header itself)
    int     pend_len, pend_pos;
} http_conn_t;
static http_conn_t s_http = { .sock = -1 };

static void pp_close(http_conn_t *c)
{
    if (c->sock >= 0) { close(c->sock); c->sock = -1; }
}

// Look up the server's address by name (the main firmware does the same for hoopfx.bin). // 2.7
static bool server_address(struct in_addr *address) // 2.7
{ // 2.7
    struct addrinfo hints; // 2.7
    struct addrinfo *found = NULL; // 2.7
    memset(&hints, 0, sizeof(hints)); // 2.7
    hints.ai_family = AF_INET; // 2.7
    hints.ai_socktype = SOCK_STREAM; // 2.7
    int err = getaddrinfo(SERVER_HOST, "80", &hints, &found); // 2.7
    if (err != 0 || found == NULL) { // 2.7
        ESP_LOGE(TAG, "Can't find " SERVER_HOST " (error %d)", err); // 2.7
        if (found) freeaddrinfo(found); // 2.7
        return false; // 2.7
    } // 2.7
    *address = ((struct sockaddr_in *)found->ai_addr)->sin_addr; // 2.7
    freeaddrinfo(found); // 2.7
    return true; // 2.7
} // 2.7

static http_conn_t *pp_open(int64_t *len)
{
    http_conn_t *c = &s_http;
    pp_close(c);
    c->pend_len = c->pend_pos = 0;

    c->sock = socket(AF_INET, SOCK_STREAM, 0);
    if (c->sock < 0) { ESP_LOGE(TAG, "No socket"); return NULL; }
    struct timeval tv = { .tv_sec = 20, .tv_usec = 0 };
    setsockopt(c->sock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(c->sock, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    struct sockaddr_in a;
    memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET;
    a.sin_port = htons(80);
    if (!server_address(&a.sin_addr)) { // 2.7 was inet_addr(SERVER_IP)
        pp_close(c); // 2.7
        return NULL; // 2.7
    } // 2.7
    if (connect(c->sock, (struct sockaddr *)&a, sizeof(a)) != 0) {
        ESP_LOGE(TAG, "Can't reach server");
        pp_close(c);
        return NULL;
    }

    // HTTP/1.0 so the server sends the file as it is (no chunks) and closes after.
    static const char req[] = "GET " PP_PATH " HTTP/1.0\r\nHost: " SERVER_HOST "\r\nConnection: close\r\n\r\n";
    if (send(c->sock, req, sizeof(req) - 1, 0) != (int)(sizeof(req) - 1)) {
        ESP_LOGE(TAG, "Send failed");
        pp_close(c);
        return NULL;
    }

    // Read until the end of the headers.
    static char hdr[HTTP_HDR_MAX];
    int got = 0, body_at = -1, status = 0;
    long clen = -1;
    while (got < (int)sizeof(hdr) - 1) {
        int n = recv(c->sock, hdr + got, sizeof(hdr) - 1 - got, 0);
        if (n <= 0) break;
        got += n;
        body_at = http_parse_header(hdr, got, &status, &clen);
        if (body_at >= 0) break;
    }
    if (body_at < 0) {
        ESP_LOGE(TAG, "No reply from server (%d bytes)", got);
        pp_close(c);
        return NULL;
    }
    if (status != 200) {
        ESP_LOGE(TAG, "Server says %d for " PP_PATH, status);
        pp_close(c);
        return NULL;
    }
    *len = clen;
    int extra = got - body_at;   // always fits: got < HTTP_HDR_MAX = sizeof(pending)
    memcpy(c->pending, hdr + body_at, extra);
    c->pend_len = extra;

    ESP_LOGI(TAG, "Firmware size %ld", (long)*len);
    if (*len > FW_SLOT) {
        ESP_LOGE(TAG, "Firmware is bigger than the 1792K slot");
        pp_close(c);
        return NULL;
    }
    return c;
}

// Read up to 'want' bytes. Returns the number read (0 = end of file).
static int read_full(http_conn_t *c, uint8_t *buf, int want)
{
    int got = 0;
    while (got < want && c->pend_pos < c->pend_len) {
        buf[got++] = c->pending[c->pend_pos++];
    }
    while (got < want) {
        int n = recv(c->sock, buf + got, want - got, 0);
        if (n <= 0) break;
        got += n;
    }
    return got;
}

// Before changing anything: Wi-Fi works, server has the firmware, and it looks right.
static bool preflight(void)
{
    if (!wifi_up()) return false;
    int64_t len = 0;
    http_conn_t *c = pp_open(&len);
    if (!c) return false;
    int got = read_full(c, s_buf, 512);
    pp_close(c);
    if (!pp_header_ok(s_buf, got)) return false;
    ESP_LOGI(TAG, "Checks passed");
    return true;
}

// ---- Download diagnostics (serial monitor) --------------------------------- // 2.7
// A CRC of every 4K block is kept as it arrives. Afterwards the flash is read // 2.7
// back and compared, which shows whether the data arrived bad (server or // 2.7
// network) or the flash copy is bad (write or read problem). // 2.7
#define FW_DIAG 1   // 1 = check the download against the flash and print the result, 0 = off // 2.7
#if FW_DIAG // 2.7
#define DIAG_BLK 4096 // 2.7
static uint32_t s_blk_crc[FW_SLOT / DIAG_BLK];   // CRC of each 4K block as it arrived // 2.7
static uint32_t s_diag_pos, s_diag_crc;           // bytes counted, CRC of the whole file // 2.7
#endif // 2.7

static void diag_start(void) // 2.7
{ // 2.7
#if FW_DIAG // 2.7
    s_diag_pos = 0; // 2.7
    s_diag_crc = 0; // 2.7
    memset(s_blk_crc, 0, sizeof(s_blk_crc)); // 2.7
#endif // 2.7
} // 2.7

static void diag_add(const uint8_t *p, int n) // 2.7
{ // 2.7
#if FW_DIAG // 2.7
    s_diag_crc = esp_rom_crc32_le(s_diag_crc, p, n); // 2.7
    while (n > 0) { // 2.7
        uint32_t b = s_diag_pos / DIAG_BLK, in = s_diag_pos % DIAG_BLK; // 2.7
        int k = (n < (int)(DIAG_BLK - in)) ? n : (int)(DIAG_BLK - in); // 2.7
        if (b < sizeof(s_blk_crc) / sizeof(s_blk_crc[0])) // 2.7
            s_blk_crc[b] = esp_rom_crc32_le(in ? s_blk_crc[b] : 0, p, k); // 2.7
        s_diag_pos += k; p += k; n -= k; // 2.7
    } // 2.7
#else // 2.7
    (void)p; (void)n; // 2.7
#endif // 2.7
} // 2.7

// Read back what was written to flash and compare it with what arrived. // 2.7
static void diag_check(uint32_t addr, bool verified) // 2.7
{ // 2.7
#if FW_DIAG // 2.7
    ESP_LOGI(TAG, "Diag: received %lu bytes, CRC32 0x%08lx (compare with the file on the PC)", // 2.7
             (unsigned long)s_diag_pos, (unsigned long)s_diag_crc); // 2.7
    uint32_t blocks = (s_diag_pos + DIAG_BLK - 1) / DIAG_BLK, bad = 0, read_err = 0; // 2.7
    for (uint32_t b = 0; b < blocks; b++) { // 2.7
        uint32_t off = b * DIAG_BLK; // 2.7
        uint32_t n = (s_diag_pos - off < DIAG_BLK) ? s_diag_pos - off : DIAG_BLK; // 2.7
        if (esp_flash_read(NULL, s_buf, addr + off, n) != ESP_OK) { read_err++; continue; } // 2.7
        if (esp_rom_crc32_le(0, s_buf, n) != s_blk_crc[b]) { // 2.7
            if (bad == 0) { // 2.7
                ESP_LOGE(TAG, "Diag: first bad block at file offset 0x%06lx (flash 0x%06lx), its first 16 bytes on flash:", // 2.7
                         (unsigned long)off, (unsigned long)(addr + off)); // 2.7
                ESP_LOGE(TAG, "Diag:   %02x %02x %02x %02x %02x %02x %02x %02x  %02x %02x %02x %02x %02x %02x %02x %02x", // 2.7
                         s_buf[0], s_buf[1], s_buf[2], s_buf[3], s_buf[4], s_buf[5], s_buf[6], s_buf[7], // 2.7
                         s_buf[8], s_buf[9], s_buf[10], s_buf[11], s_buf[12], s_buf[13], s_buf[14], s_buf[15]); // 2.7
            } // 2.7
            bad++; // 2.7
        } // 2.7
    } // 2.7
    if (read_err) ESP_LOGE(TAG, "Diag: %lu blocks could not be read back", (unsigned long)read_err); // 2.7
    if (bad) ESP_LOGE(TAG, "Diag: %lu of %lu blocks on flash differ from what arrived - flash write or read problem", // 2.7
                      (unsigned long)bad, (unsigned long)blocks); // 2.7
    else ESP_LOGI(TAG, "Diag: all %lu blocks on flash match what arrived", (unsigned long)blocks); // 2.7
    if (!verified) { // 2.7
        if (bad == 0 && read_err == 0) // 2.7
            ESP_LOGE(TAG, "Diag: flash matches the download, so the file that arrived is itself bad (server file?)"); // 2.7
        bool again = image_len_at(addr, FW_SLOT) != 0; // 2.7
        ESP_LOGW(TAG, "Diag: second check of the image: %s", again ? "OK - the first check misread the flash" : "still fails"); // 2.7
    } // 2.7
#else // 2.7
    (void)addr; (void)verified; // 2.7
#endif // 2.7
} // 2.7

// Download the firmware into ota_0 and check it.
static bool download_pp(void)
{
    const esp_partition_t *ota0 = esp_partition_find_first(ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_OTA_0, NULL);
    if (!ota0) return false;

    if (!wifi_up()) return false;
    int64_t len = 0;
    http_conn_t *c = pp_open(&len);
    if (!c) return false;

    esp_ota_handle_t ota;
    if (esp_ota_begin(ota0, OTA_WITH_SEQUENTIAL_WRITES, &ota) != ESP_OK) {
        ESP_LOGE(TAG, "esp_ota_begin failed");
        pp_close(c);
        return false;
    }
    diag_start(); // 2.7
#if FW_DIAG // 2.7
    wifi_ap_record_t ap; // 2.7
    if (esp_wifi_sta_get_ap_info(&ap) == ESP_OK) ESP_LOGI(TAG, "Diag: Wi-Fi signal %d dBm, channel %d", ap.rssi, ap.primary); // 2.7
    TickType_t t0 = xTaskGetTickCount(); // 2.7
#endif // 2.7

    bool ok = true, first = true;
    int64_t total = 0;
    int last_pc = -1;
    int last_fill = -1, last_blink = -1; // 2.7
    while (true) {
        int n = read_full(c, s_buf, sizeof(s_buf));
        if (n < (int)sizeof(s_buf) && len > 0 && total + n < len) // 2.7
            ESP_LOGE(TAG, "Diag: connection stopped early at %ld bytes (errno %d)", (long)(total + n), errno); // 2.7
        if (n < 0) { ok = false; break; }
        if (n == 0) break;
        if (first) {
            first = false;
            if (!pp_header_ok(s_buf, n)) { ok = false; break; }
        }
        diag_add(s_buf, n); // 2.7
        if (esp_ota_write(ota, s_buf, n) != ESP_OK) { ESP_LOGE(TAG, "Write failed"); ok = false; break; }
        total += n;
        if (len > 0 && s_led_strips) {
            int fill = (int)(total * LED_GREENS / len); // 2.7
            int blink = fill < LED_GREENS && ((xTaskGetTickCount() * portTICK_PERIOD_MS / 250) & 1); // 2.7
            if (fill != last_fill || blink != last_blink) { led_frame(fill, blink); last_blink = blink; } // 2.7
            led_pulse(); // 2.7.050
            if (fill != last_fill) { last_fill = fill; led_diag(fill, "downloading, %ld of %ld bytes", (long)total, (long)len); } // 2.7
        }
        if (len > 0) {
            int pc = (int)(total * 100 / len);
            if (pc / 10 != last_pc / 10) { ESP_LOGI(TAG, "Downloaded %d%%", pc); last_pc = pc; }
        }
        if (len > 0 && total >= len) break;
    }
    pp_close(c);
#if FW_DIAG // 2.7
    uint32_t ms = (uint32_t)((xTaskGetTickCount() - t0) * portTICK_PERIOD_MS); // 2.7
    ESP_LOGI(TAG, "Diag: %ld bytes in %lu.%lu s (%lu KB/s)", (long)total, (unsigned long)(ms / 1000), // 2.7
             (unsigned long)((ms % 1000) / 100), (unsigned long)(ms ? total * 1000 / ms / 1024 : 0)); // 2.7
#endif // 2.7

    if (ok && len > 0 && total != len) { ESP_LOGE(TAG, "Download incomplete (%ld of %ld)", (long)total, (long)len); ok = false; }
    if (!ok) { esp_ota_abort(ota); return false; }
    if (esp_ota_end(ota) != ESP_OK) { ESP_LOGE(TAG, "Firmware did not verify"); diag_check(ota0->address, false); return false; } // 2.7
    diag_check(ota0->address, true); // 2.7
    ESP_LOGI(TAG, "Firmware downloaded and verified (%ld bytes)", (long)total);
    return true;
}

// ---- Steps ---------------------------------------------------------------

// Checks failed before anything was changed: go back to the old firmware if
// it is still in the other slot, otherwise wait and try again.
static void give_up_safely(void)
{
    const esp_partition_t *other = esp_ota_get_next_update_partition(NULL);
    if (other && image_len_at(other->address, other->size) != 0 && !updater_at(other->address, other->size)) {
        ESP_LOGW(TAG, "Nothing changed. Going back to the old firmware in %s", other->label);
        led_flash(3, 255, 0, 0);
        if (esp_ota_set_boot_partition(other) == ESP_OK) restart_now("back to old firmware");
    }
    led_problem();
    ESP_LOGW(TAG, "Will try again in %d s", RETRY_DELAY_MS / 1000);
    wait_ms(RETRY_DELAY_MS);
    restart_now("retry");
}

static bool write_new_table(bool with_md5)
{
    static uint8_t newt[PT_LEN];
    static uint8_t check[PT_LEN];
    if (!pt_build(s_layout->table, N_ENTRIES, with_md5, newt)) {
        ESP_LOGE(TAG, "Could not build the new table");
        return false;
    }
    pinfo_t ni;
    if (!pt_parse(newt, &ni) || !pt_matches(newt, &ni, s_layout->table, N_ENTRIES)) {
        ESP_LOGE(TAG, "New table failed its own check");
        return false;
    }

    led_busy();
    ESP_LOGW(TAG, "Writing new partition table - do not power off");
    for (int attempt = 1; attempt <= 3; attempt++) {
        if (esp_flash_erase_region(NULL, PT_ADDR, 0x1000) == ESP_OK &&
            esp_flash_write(NULL, newt, PT_ADDR, PT_LEN) == ESP_OK &&
            esp_flash_read(NULL, check, PT_ADDR, PT_LEN) == ESP_OK &&
            memcmp(check, newt, PT_LEN) == 0) {
            ESP_LOGI(TAG, "New partition table written and verified");
            return true;
        }
        ESP_LOGE(TAG, "Table write attempt %d failed", attempt);
    }
    // Could not write the new one: put the old one back.
    ESP_LOGE(TAG, "Putting the old table back");
    for (int attempt = 1; attempt <= 3; attempt++) {
        if (esp_flash_erase_region(NULL, PT_ADDR, 0x1000) == ESP_OK &&
            esp_flash_write(NULL, s_table, PT_ADDR, PT_LEN) == ESP_OK &&
            esp_flash_read(NULL, check, PT_ADDR, PT_LEN) == ESP_OK &&
            memcmp(check, s_table, PT_LEN) == 0) {
            ESP_LOGI(TAG, "Old table restored");
            return false;
        }
    }
    ESP_LOGE(TAG, "Could not restore the old table - this prop will need USB");
    return false;
}

// Clear otadata (0xD000, same in every layout): with no boot slot chosen the
// bootloader starts the factory slot, which is this updater at 0x10000.
static bool clear_otadata(void)
{
    static uint8_t check[256];
    for (int attempt = 1; attempt <= 3; attempt++) {
        if (esp_flash_erase_region(NULL, NEW_OTADATA, 0x2000) != ESP_OK) continue;
        bool blank = true;
        for (uint32_t off = 0; off < 0x2000 && blank; off += sizeof(check)) {
            if (esp_flash_read(NULL, check, NEW_OTADATA + off, sizeof(check)) != ESP_OK) { blank = false; break; }
            for (int i = 0; i < (int)sizeof(check); i++) if (check[i] != 0xFF) { blank = false; break; }
        }
        if (blank) { ESP_LOGI(TAG, "Boot slot cleared - the updater starts next"); return true; }
        ESP_LOGE(TAG, "otadata clear attempt %d failed", attempt);
    }
    return false;
}

// Old patterns are not valid in the new storage area: clear it so the main
// firmware formats it cleanly. Only done once, when the layout is changed.
// This updater is built for 4MB, so it can only reach the first 4MB. On
// 8/16MB that clears the start of storage, which is enough for the firmware
// to see it is empty and format it.
static void clear_storage(void)
{
    const pdef_t *st = &s_layout->table[N_ENTRIES - 1];
    uint32_t st_end = st->offset + st->size;
    if (st_end > 0x400000) st_end = 0x400000;
    uint32_t st_len = st_end - st->offset;
    led_busy();
    ESP_LOGI(TAG, "Clearing storage area (%luK)", (unsigned long)(st_len / 1024));
    for (uint32_t off = 0; off < st_len; off += 0x10000) {
        uint32_t n = (st_len - off > 0x10000) ? 0x10000 : st_len - off;
        if (esp_flash_erase_region(NULL, st->offset + off, n) != ESP_OK) {
            ESP_LOGW(TAG, "Storage clear stopped at %luK - the firmware will format it", (unsigned long)(off / 1024));
            break;
        }
        wait_ms(1);
    }
}

static bool overlaps(uint32_t a, uint32_t alen, uint32_t b, uint32_t blen)
{
    return a < b + blen && b < a + alen;
}

static void step_convert(bool table_valid, const pinfo_t *info)
{
    const esp_partition_t *run = esp_ota_get_running_partition();
    ESP_LOGI(TAG, "Not the new layout, running from %s at 0x%lx", run->label, (unsigned long)run->address);

    uint32_t mylen = image_len_at(run->address, run->size);
    if (mylen == 0 || mylen > UPD_SLOT) { ESP_LOGE(TAG, "Own image size problem (%lu)", (unsigned long)mylen); give_up_safely(); }
    uint32_t elen = (mylen + 0xFFF) & ~0xFFFu;

    // Everything must check out before the old firmware is overwritten.
    if (!preflight()) give_up_safely();

    if (run->address != UPD_ADDR) {
        if (overlaps(run->address, run->size, UPD_ADDR, elen)) {
            // This image is where the copy has to go: move to the other slot first.
            const esp_partition_t *other = esp_ota_get_next_update_partition(NULL);
            if (!other || other->size < mylen || overlaps(other->address, elen, UPD_ADDR, elen)) {
                ESP_LOGE(TAG, "No free slot to move to - not changing anything");
                give_up_safely();
            }
            if (!copy_self_to(other->address, other->size)) { led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
            if (esp_ota_set_boot_partition(other) != ESP_OK) { ESP_LOGE(TAG, "Set boot failed"); led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
            restart_now("moved out of the way");
        }
        // Put a copy where the updater slot will be.
        if (!updater_at(UPD_ADDR, UPD_SLOT)) {
            if (!copy_self_to(UPD_ADDR, UPD_SLOT)) { led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
        } else {
            ESP_LOGI(TAG, "Copy at 0x10000 already there");
        }
    } else {
        ESP_LOGI(TAG, "Already at 0x10000");
    }

    // Keep the old table's MD5 style; add MD5 if the old table couldn't be read.
    bool with_md5 = table_valid ? info->has_md5 : true;
    if (!write_new_table(with_md5)) { led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
    clear_storage();
    if (!clear_otadata()) ESP_LOGE(TAG, "Could not clear the boot slot - the bootloader will pick one");
    restart_now("new partition table");
}

// True if a main firmware (not this updater) is intact in ota_0.
static bool firmware_ok(const esp_partition_t *ota0)
{
    return ota0 && image_len_at(ota0->address, ota0->size) != 0 && !updater_at(ota0->address, ota0->size);
}

static void start_firmware(const esp_partition_t *ota0, const char *why)
{
    if (esp_ota_set_boot_partition(ota0) != ESP_OK) {
        ESP_LOGE(TAG, "Set boot failed");
        led_problem();
        wait_ms(RETRY_DELAY_MS);
        restart_now("retry");
    }
    restart_now(why);
}

static void step_new_table(void)
{
    const esp_partition_t *run = esp_ota_get_running_partition();
    const esp_partition_t *fac = esp_partition_find_first(ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_FACTORY, NULL);
    const esp_partition_t *ota0 = esp_partition_find_first(ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_OTA_0, NULL);
    ESP_LOGI(TAG, "New layout, running from %s at 0x%lx", run->label, (unsigned long)run->address);
    if (!fac || !ota0) { ESP_LOGE(TAG, "Layout has no updater or firmware slot"); give_up_safely(); }

    if (run != fac) {
        // Running from the firmware slot: put this updater in its own slot.
        if (!updater_at(fac->address, fac->size)) {
            if (!copy_self_to(fac->address, fac->size)) { led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
        }
        if (esp_ota_set_boot_partition(fac) != ESP_OK) { ESP_LOGE(TAG, "Set boot failed"); led_problem(); wait_ms(RETRY_DELAY_MS); restart_now("retry"); }
        restart_now("moved to the updater slot");
    }

    // Switched on (not restarted by the firmware) and the firmware is fine:
    // just start it. This is what happens after flashing both by USB.
    esp_reset_reason_t why = esp_reset_reason();
    if ((why == ESP_RST_POWERON || why == ESP_RST_EXT) && firmware_ok(ota0)) {
        ESP_LOGI(TAG, "Switched on with good firmware - starting it, no update");
        start_firmware(ota0, "start firmware");
    }

    // Fetch the firmware. If it keeps failing and the old firmware is still
    // intact (nothing written yet), go back to it rather than stay stuck here.
    int tries = 0;
    while (!download_pp()) {
        tries++;
        if (tries >= MAX_FW_TRIES && firmware_ok(ota0)) {
            ESP_LOGW(TAG, "Gave up after %d tries - going back to the firmware already on the prop", tries);
            led_flash(3, 255, 0, 0);
            start_firmware(ota0, "back to the old firmware");
        }
        led_problem();
        ESP_LOGW(TAG, "Download failed (%d), trying again in %d s", tries, RETRY_DELAY_MS / 1000);
        wait_ms(RETRY_DELAY_MS);
    }

    ESP_LOGI(TAG, "All done - starting the firmware");
    led_flash(2, 255, 255, 255);
    start_firmware(ota0, "start firmware");
}

void app_main(void)
{
    ESP_LOGI(TAG, "=== Pixel Props partition updater ===");

    // If the old bootloader uses rollback, tell it this image is fine.
    esp_ota_mark_app_valid_cancel_rollback();

    // Never erase NVS here: it holds the Wi-Fi details and settings.
    esp_err_t e = nvs_flash_init();
    if (e != ESP_OK) ESP_LOGE(TAG, "NVS init: %s", esp_err_to_name(e));

    led_init();

    // Old name is deprecated in ESP-IDF 6 but still works (warning only).
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wdeprecated-declarations"
    bool encrypted = esp_flash_encryption_enabled();
#pragma GCC diagnostic pop
    if (encrypted) {
        ESP_LOGE(TAG, "Flash encryption is on - this updater can't be used");
        give_up_safely();
    }

    // The main firmware uses the flash size in the BOOTLOADER header (at
    // 0x1000), which can't be changed over Wi-Fi. If it says more than the
    // chip has, the firmware would stop at start-up, so don't go on.
    uint32_t phys = 0;
    esp_flash_get_physical_size(NULL, &phys);
    esp_image_header_t bh;
    uint32_t boot_size = 0;
    if (esp_flash_read(NULL, &bh, 0x1000, sizeof(bh)) == ESP_OK && bh.magic == ESP_IMAGE_HEADER_MAGIC) {
        boot_size = (1024u * 1024u) << bh.spi_size;
    }
    ESP_LOGI(TAG, "Flash chip %luMB, bootloader header says %luMB",
             (unsigned long)(phys >> 20), (unsigned long)(boot_size >> 20));
    if (boot_size == 0 || boot_size > phys) {
        ESP_LOGE(TAG, "Bootloader header flash size is wrong for this chip - the main firmware would not start, not changing anything");
        give_up_safely();
    }

    // Pick the biggest layout that fits both the chip and the bootloader header.
    uint32_t usable = boot_size < phys ? boot_size : phys;
    for (int i = 0; i < (int)(sizeof(LAYOUTS) / sizeof(LAYOUTS[0])); i++) {
        if (usable >= LAYOUTS[i].flash_size) { s_layout = &LAYOUTS[i]; break; }
    }
    if (!s_layout) {
        ESP_LOGE(TAG, "Flash is only %luK - not changing anything", (unsigned long)(phys / 1024));
        give_up_safely();
    }
    // The table must not go past the end of the chip.
    const pdef_t *last = &s_layout->table[N_ENTRIES - 1];
    if (last->offset + last->size > phys) {
        ESP_LOGE(TAG, "Layout is bigger than the flash - not changing anything");
        give_up_safely();
    }
    ESP_LOGI(TAG, "Using the %luMB layout", (unsigned long)(s_layout->flash_size >> 20));

    if (esp_flash_read(NULL, s_table, PT_ADDR, PT_LEN) != ESP_OK) {
        ESP_LOGE(TAG, "Can't read partition table");
        give_up_safely();
    }
    pinfo_t info;
    bool valid = pt_parse(s_table, &info);
    if (valid) print_table(s_table, &info);
    else ESP_LOGW(TAG, "Partition table could not be read - it will be replaced");

    if (valid && pt_matches(s_table, &info, s_layout->table, N_ENTRIES)) {
        step_new_table();
    } else {
        step_convert(valid, &info);
    }
}
