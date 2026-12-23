// Pixel Remote: test wrist remote for Pixel Props, for the LilyGO T-Watch 2020 V1 (or V3: idf.py menuconfig).
//
// It connects to one prop over Bluetooth, the same way the phone app does, and sends the same commands:
//   sa play, sp pause, ss stop, sf next, sc back, b1 to b7 brightness, and j? once to ask the version.
// It never saves anything on the prop, and the prop firmware needs no changes.
//
// main.cpp       what happens when you tap        screens.h      what the screens look like
// prop_link.cpp  Bluetooth                        watch_hw.cpp   the watch's own parts
// canvas.h       drawing and text                 patterns.h     the pattern pictures kept on the watch
#include <string.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "nvs_flash.h"
#include "prop_link.h"
#include "screens.h"
#include "watch_hw.h"

#define REMOTE_VERSION   "0.4"
#define SCREEN_OFF_MS    60000   // the screen goes dark after this long without a touch; the prop stays connected
#define BUZZ_MS          40
#define PATTERN_STEP_MS  30      // the pattern moves along one dot this often

Canvas screen;
static Prop chosen;
static uint32_t millis() { return (uint32_t)(esp_timer_get_time() / 1000); }

static const char *BUTTON_SENDS[B_COUNT] = {"sc", "sa", "sf", "sp", "ss"};
#define TAG_BRIGHT 0x40                        // tag = TAG_BRIGHT + level, or the button number

static Link shown = L_LIST;
static bool redraw = true, screen_on = true, was_scanning = false;
static int page = 0, shown_found = -1, in_use = -1, level = 0, shown_top = 5;
static int flash_button = -1;                  // a button drawn in another colour for a moment
static bool buzzing = false;
static Playing playing;                        // what the prop says it is playing
static Tile tile;                              // and its picture
static int pattern_at = 0;                     // how far it has moved along
static uint32_t pattern_ms = 0;
static uint32_t buzz_until = 0, flash_until = 0, touched_ms = 0, battery_ms = 0;

static void flash(int b, Look look, uint32_t ms)      // only one at a time: the one before goes back to normal
{
  if (flash_button >= 0 && flash_button != b) draw_button(screen, flash_button, flash_button == in_use ? LOOK_IN_USE : LOOK_NORMAL);
  draw_button(screen, b, look);
  flash_button = b; flash_until = millis() + ms;
}

static void show_battery()
{
  battery_ms = millis();
  draw_battery(screen, battery_percent(), battery_charging());
}

static void screen_power(bool on)
{
  if (on == screen_on) return;
  screen_on = on;
  lcd_power(on);
  if (on) touched_ms = millis();
}

static void start_scan()
{
  page = 0; redraw = true;
  link_scan();
}

static void leave()                            // back to the list
{
  link_leave();
  start_scan();
}

static void draw_all()
{
  redraw = false;
  shown = link_state(); shown_top = link_bright_top(); was_scanning = link_scanning();
  switch (shown)
  {
    case L_LIST:
    {
      static Prop copy[MAX_PROPS];
      shown_found = link_props(copy);
      draw_list(screen, copy, shown_found, page, was_scanning);
      break;
    }
    case L_CONNECTING: draw_message(screen, chosen.name, "Connecting...", "", "", C_CYAN, "Cancel"); break;
    case L_READY:      draw_remote(screen, chosen.name, in_use, level, shown_top); draw_pattern(screen, playing, tile, pattern_at); break;
    case L_LOST:       draw_message(screen, chosen.name, "Lost the prop", "Trying to get it back...", "", C_RED, "Back to list"); break;
    case L_LOCKED:     draw_message(screen, chosen.name, "This prop has a password", "This test remote can't", "enter one yet", C_RED, "Back to list"); break;
    case L_FAILED:     draw_message(screen, chosen.name, "Couldn't connect", "Try again, closer to", "the prop", C_RED, "Back to list"); break;
  }
  show_battery();
}

static void tapped(int x, int y)
{
  ESP_LOGI("remote", "Tap at %d, %d", x, y);
  if (shown != link_state()) return;             // the screen is about to change: ignore it
  if (shown == L_LIST)
  {
    if (inside(R_SCAN, x, y) && !link_scanning()) { start_scan(); return; }
    if (inside(R_MORE, x, y) && shown_found > PROPS_PER_PAGE)
    {
      page = (page + 1) * PROPS_PER_PAGE < shown_found ? page + 1 : 0;
      redraw = true; return;
    }
    for (int i = 0; i < PROPS_PER_PAGE; i++)
    {
      int n = page * PROPS_PER_PAGE + i;
      if (n >= shown_found || !inside(R_LIST[i], x, y)) continue;
      static Prop copy[MAX_PROPS];
      link_props(copy);
      chosen = copy[n];
      in_use = -1; level = 0; redraw = true;
      link_connect(chosen);
      return;
    }
  }
  else if (shown == L_READY)
  {
    if (inside(R_LEAVE, x, y)) { leave(); return; }
    int b = button_at(x, y);
    if (b >= 0)
    {
      flash(b, LOOK_PRESSED, 3000);                               // until the prop answers
      link_send(BUTTON_SENDS[b], b);
    }
    else if (inside(R_BRIGHT, x, y))
    {
      int n = bright_at(x, shown_top);
      char s[3] = {'b', (char)('0' + n), 0};
      link_send(s, TAG_BRIGHT + n);
    }
  }
  else if (inside(R_CENTRE, x, y)) leave();
}

static void sent(int tag, bool ok)             // the prop has taken a command, or it failed
{
  if (ok) { motor_on(true); buzz_until = millis() + BUZZ_MS; buzzing = true; }
  if (shown != L_READY || redraw) return;
  if (tag >= TAG_BRIGHT)
  {
    if (ok) { level = tag - TAG_BRIGHT; draw_brightness(screen, level, shown_top); }
    return;
  }
  if (ok && (tag == B_PLAY || tag == B_PAUSE || tag == B_STOP) && tag != in_use)
  {
    int old = in_use;
    in_use = tag;
    if (old >= 0) draw_button(screen, old, LOOK_NORMAL);
  }
  flash(tag, ok ? LOOK_IN_USE : LOOK_FAILED, ok ? 300 : 800);
}

static void pattern_tick()                     // keeps up with the prop, and moves the picture while it plays
{
  bool changed = link_playing(playing);
  if (changed) tile.load(pattern_bmp(picture_name(playing)));
  if (shown != L_READY || redraw) return;
  if (changed) { pattern_at = 0; draw_pattern(screen, playing, tile, pattern_at); }
  else if (screen_on && playing.state == PLAY_ON && tile.w && millis() - pattern_ms >= PATTERN_STEP_MS)
  {
    pattern_ms = millis();
    pattern_at = (pattern_at + 1) % tile.w;
    draw_picture(screen, playing, tile, pattern_at);
  }
}

static void touch_tick()                       // acts when the finger lands
{
  static bool down = false;
  static uint32_t up_ms = 0;
  int x, y;
  bool now = touch_read(x, y);
  if (now) { touched_ms = millis(); up_ms = 0; }
  if (now && !down)
  {
    down = true;
    if (!screen_on) screen_power(true);        // the touch that wakes the screen does nothing else
    else tapped(x, y);
  }
  else if (!now && down)                       // lifted for 40 ms, so one press can't count twice
  {
    if (!up_ms) up_ms = millis() | 1;
    else if (millis() - up_ms > 40) down = false;
  }
}

extern "C" void app_main()
{
  ESP_LOGI("remote", "Pixel Remote " REMOTE_VERSION);
  esp_err_t e = nvs_flash_init();              // the Bluetooth radio keeps its tuning here
  if (e == ESP_ERR_NVS_NO_FREE_PAGES || e == ESP_ERR_NVS_NEW_VERSION_FOUND) { ESP_ERROR_CHECK(nvs_flash_erase()); e = nvs_flash_init(); }
  ESP_ERROR_CHECK(e);
  hw_begin();
  link_begin();
  touched_ms = millis();
  start_scan();

  for (;;)
  {
    if (side_button_pressed()) screen_power(!screen_on);         // held for 4 seconds, the watch switches itself off
    touch_tick();
    uint8_t tag; bool ok;
    while (link_result(tag, ok)) sent(tag, ok);
    if (buzzing && (int32_t)(millis() - buzz_until) >= 0) { motor_on(false); buzzing = false; }

    if (link_state() != shown || (shown == L_READY && link_bright_top() != shown_top)) redraw = true;
    if (shown == L_LIST && (link_prop_count() != shown_found || link_scanning() != was_scanning)) redraw = true;
    pattern_tick();
    if (redraw) { flash_button = -1; draw_all(); }
    if (flash_button >= 0 && (int32_t)(millis() - flash_until) >= 0)
    {
      draw_button(screen, flash_button, flash_button == in_use ? LOOK_IN_USE : LOOK_NORMAL);
      flash_button = -1;
    }
    if (screen_on && millis() - battery_ms > 10000) show_battery();
    if (screen_on && millis() - touched_ms > SCREEN_OFF_MS) screen_power(false);
    lcd_flush(screen);
    vTaskDelay(pdMS_TO_TICKS(10));
  }
}
