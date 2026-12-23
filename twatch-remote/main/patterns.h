// The pattern pictures kept on the watch (main/patterns, the same files as the phone app's sample patterns),
// and making one ready for the screen. To add one: put its .bmp in main/patterns, then add it to
// main/CMakeLists.txt and to this list, as X(file name, "name the prop sends").
#pragma once
#include <stdint.h>
#include <string.h>

#define PATTERNS(X) \
  X(Flash_RGB, "!Flash RGB") \
  X(Rainbow, "!Rainbow") \
  X(Rainbow_Rotate, "!R Rotate") \
  X(SM_sine, "SM_sine") \
  X(Sparkles, "!Sparkles") \
  X(a62, "a62") \
  X(arrow_blue_green, "arrow_blue_green") \
  X(burst_blue_sun, "burst_blue_sun") \
  X(burst_flower_rbw, "burst_flower_rbw") \
  X(chaser_sparkle, "chaser_sparkle") \
  X(cretan_meander_rbw, "cretan_meander_rbw") \
  X(element_flames_blue_2, "element_flames_blue_2") \
  X(element_lightning_sunset, "element_lightning_sunset") \
  X(fabricbl, "fabricbl") \
  X(flake1, "flake1") \
  X(flower_of_life_rainbow_1, "flower_of_life_rainbow_1") \
  X(greek_rainbow_01, "greek_rainbow_01") \
  X(mooncake, "mooncake") \
  X(sacred_honeycomb_teal, "sacred_honeycomb_teal") \
  X(science_rbw_waveform, "science_rbw_waveform") \
  X(snowfall, "snowfall") \
  X(spiral, "spiral") \
  X(stars_grad_sunset_sparkle, "stars_grad_sunset_sparkle") \
  X(zbears2, "zbears2")

#define X(file, name) extern const uint8_t file##_bmp[] asm("_binary_" #file "_bmp_start");
PATTERNS(X)
#undef X

inline const uint8_t *pattern_bmp(const char *name)              // nullptr: this one isn't on the watch
{
#define X(file, called) if (!strcmp(name, called)) return file##_bmp;
  PATTERNS(X)
#undef X
  return nullptr;
}

// One repeat of a pattern, turned the way it looks in the air: time runs across and the LEDs run up and down.
struct Tile {
  static const int H = 36, MAX_W = 240;
  int w = 0;                                                     // 0 = no picture
  uint16_t px[H * MAX_W];                                        // in the screen's byte order

  void load(const uint8_t *bmp)
  {
    w = 0;
    if (!bmp) return;
    auto u32 = [&](int at) { return bmp[at] | bmp[at + 1] << 8 | bmp[at + 2] << 16 | bmp[at + 3] << 24; };
    const int leds = u32(18), rows = u32(22), bits = bmp[28] | bmp[29] << 8, line = (leds * bits + 31) / 32 * 4;
    if (leds <= 0 || rows <= 0 || (bits != 8 && bits != 24)) return;
    const uint8_t *data = bmp + u32(10), *palette = bmp + 14 + u32(14);
    w = (rows * H + leds / 2) / leds;
    w = w < 1 ? 1 : w > MAX_W ? MAX_W : w;
    for (int y = 0; y < H; y++) for (int x = 0; x < w; x++)      // each dot is the average of the part it covers
    {
      int l0 = y * leds / H, l1 = (y + 1) * leds / H, r0 = x * rows / w, r1 = (x + 1) * rows / w, sum[3] = {}, n = 0;
      if (l1 <= l0) l1 = l0 + 1;
      if (r1 <= r0) r1 = r0 + 1;
      for (int r = r0; r < r1; r++) for (int l = l0; l < l1; l++, n++)
      {
        const uint8_t *c = bits == 8 ? palette + 4 * data[r * line + l] : data + r * line + 3 * l;
        for (int i = 0; i < 3; i++) sum[i] += c[i];              // blue, green, red
      }
      uint16_t c = (sum[2] / n & 0xF8) << 8 | (sum[1] / n & 0xFC) << 3 | sum[0] / n >> 3;
      px[y * w + x] = (uint16_t)(c << 8 | c >> 8);
    }
  }
};
