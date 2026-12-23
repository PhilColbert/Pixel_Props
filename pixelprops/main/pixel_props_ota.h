#ifndef PIXEL_PROPS_OTA_H
#define PIXEL_PROPS_OTA_H

/*
static esp_err_t event_handler(void *ctx, system_event_t *event);
static bool read_past_http_header(char text[], int total_len, esp_ota_handle_t update_handle);
static bool connect_to_http_server();
static void __attribute__((noreturn)) task_fatal_error();
static void ota_example_task(void *pvParameter);
*/
void update_hoopfx(bool pixel_props_live);

/* 2.7 Restart into the updater if the prop has one (does not return then).
   Returns false, having changed nothing, if there is no updater. */
bool update_via_updater(void); // 2.7
/* 2.7 Replace the updater over Wi-Fi if the server's hoopfx.bin differs from the one in the // 2.7
   prop's updater slot (or that one is damaged). Firmware untouched; safe if the power goes. */ // 2.7
void update_refresh_updater(void); // 2.7
bool update_has_updater_slot(void); // 2.7 converted prop (has the updater slot)?

#include <stddef.h>

/* The app's "^ok" reply. Returns true if the message was that reply and we were waiting for it. */
bool update_handle_app_reply(const char *data, size_t length);

/* Provided by main.cpp, which owns the Bluetooth connection. */
bool update_app_connected(void);
void update_send_to_app(const char *message);
/* 2.7 Update diagnostics: prints a line on the serial monitor and sends it to the app as {-ouL<text>. */
void update_log(const char *fmt, ...); // 2.7
/* 2.7 Old download route LEDs: spoke 1 LEDs 1 and 7 purple, LEDs 2-6 green progress (filled 0-5), // 2.7
   every other LED off. With blink, the next unlit green blinks every 250 ms. */ // 2.7
void update_leds(int filled, bool blink); // 2.7
/* 2.7.029 LED 5 flashing purple while the prop gets ready for the download: turn it on/off. */ // 2.7
void update_busy_blink(void); // 2.7
/* 2.7.050 LED 8 pulsing purple all through an update: delay(ms) that keeps it going, and stop. */ // 2.7
void update_wait(int ms); // 2.7
void update_pulse_stop(void); // 2.7


#endif /* OTA_H */

