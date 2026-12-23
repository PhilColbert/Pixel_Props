// Pixel Remote: everything that is drawn, and which part of the screen does what.
// Nothing in here talks to the watch hardware or Bluetooth.
#pragma once
#include <stdint.h>
#include <string>
#include "canvas.h"
#include "patterns.h"
#include "fonts/FreeSans9pt7b.h"
#include "fonts/FreeSansBold9pt7b.h"
#include "fonts/FreeSansBold12pt7b.h"

#define MAX_PROPS      12
#define PROPS_PER_PAGE 4

struct Prop {
  char name[24];
  uint8_t addr[6];  // Bluetooth address, in the order the radio uses
  uint8_t addr_type;
};

// What the prop says it is playing
enum PlayState : uint8_t { PLAY_UNKNOWN, PLAY_ON, PLAY_PAUSED, PLAY_STOPPED };
struct Playing {
  PlayState state;
  char item[40];    // the step in the sequence: a pattern, or an effect such as "!Fade In"
  char file[40];    // the pattern it shows
};

struct Rect { int16_t x, y, w, h; };
inline bool inside(const Rect &r, int x, int y) { return x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h; }

// ---- colours: each button has its own ----
constexpr uint16_t rgb(int r, int g, int b) { return (uint16_t)((r & 0xF8) << 8 | (g & 0xFC) << 3 | b >> 3); }
// The same colour, darker: part is out of 100
constexpr uint16_t darker(uint16_t c, int part)
{
  return (uint16_t)((c >> 11) * part / 100 << 11 | ((c >> 5) & 63) * part / 100 << 5 | (c & 31) * part / 100);
}
const uint16_t C_BACK = 0x0000, C_PANEL = rgb(34, 38, 46), C_TEXT = 0xFFFF, C_DIM = rgb(150, 158, 170);
const uint16_t C_ORANGE = rgb(255, 138, 40), C_CYAN = rgb(40, 210, 255), C_GREEN = rgb(50, 225, 100), C_RED = rgb(255, 50, 60);
const uint16_t C_YELLOW = rgb(255, 215, 40), C_BLUE = rgb(70, 120, 255), C_PURPLE = rgb(175, 90, 255), C_PINK = rgb(255, 80, 190);
const uint16_t RAINBOW[7] = {C_PURPLE, C_BLUE, C_CYAN, C_GREEN, C_YELLOW, C_ORANGE, C_RED};

// ---- where things are, on the 240 x 240 screen ----
const Rect R_LEAVE = {0, 0, 44, 40};
enum Button { B_BACK, B_PLAY, B_NEXT, B_PAUSE, B_STOP, B_COUNT };
const Rect R_BUTTON[B_COUNT] = {
  {4, 92, 68, 52}, {78, 92, 84, 52}, {168, 92, 68, 52},
  {4, 148, 113, 40}, {123, 148, 113, 40} };
const uint16_t BUTTON_COLOUR[B_COUNT] = {C_BLUE, C_GREEN, C_PURPLE, C_YELLOW, C_RED};
enum Look { LOOK_NORMAL, LOOK_PRESSED, LOOK_IN_USE, LOOK_FAILED };
const Rect R_BRIGHT = {0, 190, 240, 50};
const int PATTERN_Y = 36, NAME_Y = PATTERN_Y + Tile::H;    // the pattern being played, and its name under it
const Rect R_LIST[PROPS_PER_PAGE] = { {4, 38, 232, 36}, {4, 78, 232, 36}, {4, 118, 232, 36}, {4, 158, 232, 36} };
const Rect R_SCAN = {4, 200, 142, 38}, R_MORE = {152, 200, 84, 38};
const Rect R_CENTRE = {50, 180, 140, 46};

inline int button_at(int x, int y)
{
  for (int i = 0; i < B_COUNT; i++) if (inside(R_BUTTON[i], x, y)) return i;
  return -1;
}
// The brightness bars fill the width: which one is under x, 1 to top
inline int bright_at(int x, int top) { int n = x * top / 240 + 1; return n < 1 ? 1 : n > top ? top : n; }

inline void text(Canvas &t, const std::string &s, int x, int y, const GFXfont *f, uint16_t c, int datum)
{
  t.drawText(s, x, y, f, c, datum);
}
inline std::string fit(const std::string &s, const GFXfont *f, int w)      // cut to w wide, ending in ".."
{
  if (Canvas::textWidth(s, f) <= w) return s;
  std::string cut = s;
  while (cut.length() > 1 && Canvas::textWidth(cut + "..", f) > w) cut.pop_back();
  return cut + "..";
}

inline void draw_battery(Canvas &t, int pct, bool charging)      // the watch's own battery, top right
{
  t.fillRect(196, 8, 44, 18, C_BACK);
  uint16_t c = charging ? C_GREEN : pct <= 15 ? C_RED : C_DIM;
  t.drawRect(202, 10, 28, 14, c); t.fillRect(230, 14, 3, 6, c);
  if (pct < 0) return;                                              // not known
  t.fillRect(204, 12, 24 * (pct > 100 ? 100 : pct) / 100, 10, c);
}

// Normal: its own colour on a dark button. Pressed: white. In use, or just taken by the prop: filled with its
// colour. Failed: a white "!" on red.
inline void draw_button(Canvas &t, int b, Look look)
{
  const Rect &r = R_BUTTON[b];
  uint16_t own = BUTTON_COLOUR[b], c = look == LOOK_NORMAL ? own : look == LOOK_FAILED ? C_TEXT : C_BACK;
  uint16_t fill = look == LOOK_NORMAL ? darker(own, 22) : look == LOOK_PRESSED ? C_TEXT : look == LOOK_IN_USE ? own : C_RED;
  t.fillRoundRect(r.x, r.y, r.w, r.h, 10, fill);
  t.drawRoundRect(r.x, r.y, r.w, r.h, 10, look == LOOK_NORMAL ? own : fill);
  int x = r.x + r.w / 2, y = r.y + r.h / 2;
  if (look == LOOK_FAILED) { text(t, "!", x, y, &FreeSansBold12pt7b, c, MC_DATUM); return; }
  switch (b)
  {
    case B_BACK: t.fillTriangle(x + 12, y - 15, x + 12, y + 15, x - 10, y, c); t.fillRect(x - 15, y - 15, 5, 31, c); break;
    case B_NEXT: t.fillTriangle(x - 12, y - 15, x - 12, y + 15, x + 10, y, c); t.fillRect(x + 11, y - 15, 5, 31, c); break;
    case B_PLAY: t.fillTriangle(x - 14, y - 22, x - 14, y + 22, x + 21, y, c); break;
    case B_PAUSE: t.fillRect(x - 10, y - 13, 7, 26, c); t.fillRect(x + 3, y - 13, 7, 26, c); break;
    case B_STOP: t.fillRect(x - 12, y - 12, 24, 24, c); break;
  }
}

// level: the one last sent from the watch, 0 = none yet
inline void draw_brightness(Canvas &t, int level, int top)
{
  t.fillRect(R_BRIGHT.x, R_BRIGHT.y, R_BRIGHT.w, R_BRIGHT.h, C_BACK);
  for (int i = 1; i <= top; i++)
  {
    int x0 = 240 * (i - 1) / top, x1 = 240 * i / top, h = 22 + 26 * i / top;
    uint16_t own = RAINBOW[(i - 1) * 6 / (top - 1)], c = i > level ? darker(own, 30) : own;
    t.fillRoundRect(x0 + 2, 238 - h, x1 - x0 - 4, h, 4, c);
    text(t, std::to_string(i), (x0 + x1) / 2, 228, &FreeSansBold9pt7b, i > level ? own : C_BACK, MC_DATUM);
  }
}

inline void draw_top(Canvas &t, const char *name, uint16_t dot)
{
  t.fillRect(0, 0, 196, 36, C_BACK);
  t.fillTriangle(22, 9, 22, 27, 10, 18, C_ORANGE);
  text(t, fit(name, &FreeSansBold9pt7b, 128), 44, 18, &FreeSansBold9pt7b, C_TEXT, ML_DATUM);
  t.fillCircle(186, 18, 5, dot);
}

// "!00fabricbl" is the pattern fabricbl, built into the prop. "!Rainbow" and the like are effects.
inline const char *pattern_name(const char *s)
{
  return s[0] == '!' && s[1] >= '0' && s[1] <= '9' && s[2] >= '0' && s[2] <= '9' && s[3] ? s + 3 : s;
}
inline bool borrows_picture(const char *item) { return !strcmp(item, "!Fade In") || !strcmp(item, "!Fade Out") || !strcmp(item, "!Hue Change"); }
// The name of the picture that goes with it
inline const char *picture_name(const Playing &p) { return pattern_name(borrows_picture(p.item) ? p.file : p.item); }
inline std::string readable(const char *s)                       // burst_blue_sun: burst blue sun, !Rainbow: Rainbow
{
  s = pattern_name(s);
  std::string r = s[0] == '!' ? s + 1 : s;
  for (char &c : r) if (c == '_') c = ' ';
  return r;
}
inline std::string title(const Playing &p)
{
  if (p.state == PLAY_STOPPED) return "Stopped";
  if (p.state == PLAY_UNKNOWN || !p.item[0]) return p.state == PLAY_PAUSED ? "Paused" : "Waiting for next pattern";
  std::string s = readable(p.item);
  if (borrows_picture(p.item) && p.file[0]) s += ": " + readable(p.file);
  return p.state == PLAY_PAUSED ? "Paused: " + s : s;
}

// Only the moving picture, or a dark band if there is none
inline void draw_picture(Canvas &t, const Playing &p, const Tile &tile, int from)
{
  if (tile.w && p.state != PLAY_STOPPED) for (int y = 0; y < Tile::H; y++) t.tileRow(PATTERN_Y + y, tile.px + y * tile.w, tile.w, from);
  else t.fillRect(0, PATTERN_Y, 240, Tile::H, C_PANEL);
}
inline void draw_pattern(Canvas &t, const Playing &p, const Tile &tile, int from)
{
  bool pic = tile.w && p.state != PLAY_STOPPED;
  draw_picture(t, p, tile, from);
  t.fillRect(0, NAME_Y, 240, 20, C_BACK);
  // Without a picture the name goes in the band
  text(t, fit(title(p), &FreeSans9pt7b, 232), 120, pic ? NAME_Y + 9 : PATTERN_Y + Tile::H / 2 - 1, &FreeSans9pt7b,
       p.state == PLAY_ON ? C_TEXT : p.state == PLAY_PAUSED ? C_YELLOW : p.state == PLAY_STOPPED ? C_RED : C_DIM, MC_DATUM);
}

inline void draw_remote(Canvas &t, const char *name, int in_use, int level, int top)
{
  t.fillScreen(C_BACK);
  draw_top(t, name, C_GREEN);
  for (int i = 0; i < B_COUNT; i++) draw_button(t, i, i == in_use ? LOOK_IN_USE : LOOK_NORMAL);
  draw_brightness(t, level, top);
}

inline void draw_box(Canvas &t, const Rect &r, const char *s, uint16_t c)
{
  t.fillRoundRect(r.x, r.y, r.w, r.h, 8, C_PANEL);
  text(t, s, r.x + r.w / 2, r.y + r.h / 2 - 1, &FreeSansBold9pt7b, c, MC_DATUM);
}

inline void draw_list(Canvas &t, const Prop *p, int n, int page, bool scanning)
{
  t.fillScreen(C_BACK);
  const char *title = "Pixel Remote";
  for (int i = 0, x = 8; title[i]; i++)
  {
    std::string letter(1, title[i]);
    text(t, letter, x, 18, &FreeSansBold9pt7b, RAINBOW[i * 7 / 12], ML_DATUM);
    x += Canvas::textWidth(letter, &FreeSansBold9pt7b);
  }
  for (int i = 0; i < PROPS_PER_PAGE && page * PROPS_PER_PAGE + i < n; i++)
  {
    const Rect &r = R_LIST[i];
    uint16_t own = RAINBOW[(page * PROPS_PER_PAGE + i) * 2 % 7];   // neighbours get colours well apart
    t.fillRoundRect(r.x, r.y, r.w, r.h, 8, darker(own, 25));
    text(t, fit(p[page * PROPS_PER_PAGE + i].name, &FreeSans9pt7b, r.w - 40), r.x + 12, r.y + r.h / 2 - 1, &FreeSans9pt7b, C_TEXT, ML_DATUM);
    int x = r.x + r.w - 18, y = r.y + r.h / 2;
    t.fillTriangle(x, y - 7, x, y + 7, x + 7, y, own);
  }
  if (n == 0)
  {
    text(t, scanning ? "Looking for props..." : "No props found", 120, 96, &FreeSans9pt7b, C_TEXT, MC_DATUM);
    if (!scanning) text(t, "Is the prop switched on?", 120, 124, &FreeSans9pt7b, C_DIM, MC_DATUM);
  }
  draw_box(t, R_SCAN, scanning ? "Looking..." : "Look again", scanning ? C_DIM : C_CYAN);
  if (n > PROPS_PER_PAGE) draw_box(t, R_MORE, "More", C_PINK);
}

// A message with one button, for connecting, reconnecting and problems
inline void draw_message(Canvas &t, const char *name, const char *l1, const char *l2, const char *l3, uint16_t c, const char *button)
{
  t.fillScreen(C_BACK);
  text(t, fit(name, &FreeSansBold12pt7b, 224), 120, 56, &FreeSansBold12pt7b, C_TEXT, MC_DATUM);
  text(t, l1, 120, 96, &FreeSans9pt7b, c, MC_DATUM);
  text(t, l2, 120, 122, &FreeSans9pt7b, C_DIM, MC_DATUM);
  text(t, l3, 120, 146, &FreeSans9pt7b, C_DIM, MC_DATUM);
  draw_box(t, R_CENTRE, button, C_ORANGE);
}
