// The picture of the 240 x 240 screen in memory, and the drawing used by screens.h.
// lcd_flush() in watch_hw.cpp sends the rows that have changed to the screen.
#pragma once
#include <stdint.h>
#include <string>

#define PROGMEM
struct GFXglyph { uint16_t bitmapOffset; uint8_t width, height, xAdvance; int8_t xOffset, yOffset; };
struct GFXfont { const uint8_t *bitmap; const GFXglyph *glyph; uint16_t first, last; uint8_t yAdvance; };

enum { ML_DATUM, MC_DATUM };     // where x, y is in a piece of text: middle left, or the centre

class Canvas {
public:
  static const int SIZE = 240, STRIP_ROWS = 60, STRIPS = SIZE / STRIP_ROWS;
  uint16_t *strip[STRIPS] = {};                // set up by lcd_begin()
  int dirty_top = SIZE, dirty_end = 0;         // rows changed since the last flush

  void fillRect(int x, int y, int w, int h, uint16_t c)
  {
    int x1 = x + w, y1 = y + h;
    if (x < 0) x = 0;
    if (y < 0) y = 0;
    if (x1 > SIZE) x1 = SIZE;
    if (y1 > SIZE) y1 = SIZE;
    if (x >= x1 || y >= y1) return;
    if (y < dirty_top) dirty_top = y;
    if (y1 > dirty_end) dirty_end = y1;
    uint16_t v = (uint16_t)(c << 8 | c >> 8);  // the screen wants the high byte first
    for (; y < y1; y++)
    {
      uint16_t *row = strip[y / STRIP_ROWS] + (y % STRIP_ROWS) * SIZE;
      for (int i = x; i < x1; i++) row[i] = v;
    }
  }
  // A row of ready-made dots, already in the screen's byte order, repeated across the whole width
  void tileRow(int y, const uint16_t *dots, int n, int from)
  {
    if (y < dirty_top) dirty_top = y;
    if (y + 1 > dirty_end) dirty_end = y + 1;
    uint16_t *row = strip[y / STRIP_ROWS] + (y % STRIP_ROWS) * SIZE;
    for (int i = 0, k = from % n; i < SIZE; i++) { row[i] = dots[k]; if (++k == n) k = 0; }
  }
  void fillScreen(uint16_t c) { fillRect(0, 0, SIZE, SIZE, c); }
  void drawRect(int x, int y, int w, int h, uint16_t c)
  {
    fillRect(x, y, w, 1, c); fillRect(x, y + h - 1, w, 1, c);
    fillRect(x, y, 1, h, c); fillRect(x + w - 1, y, 1, h, c);
  }
  void fillRoundRect(int x, int y, int w, int h, int r, uint16_t c)
  {
    for (int j = 0; j < h; j++) { int s = inset(j, h, r); fillRect(x + s, y + j, w - 2 * s, 1, c); }
  }
  void drawRoundRect(int x, int y, int w, int h, int r, uint16_t c)
  {
    for (int j = 0; j < h; j++)
    {
      int s = inset(j, h, r), n = 1;                             // n: how far the edge runs sideways in this row
      if (j == 0 || j == h - 1) { fillRect(x + s, y + j, w - 2 * s, 1, c); continue; }
      int out = inset(j < h / 2 ? j - 1 : j + 1, h, r);
      if (out - s > 1) n = out - s;
      fillRect(x + s, y + j, n, 1, c); fillRect(x + w - s - n, y + j, n, 1, c);
    }
  }
  void fillCircle(int x, int y, int r, uint16_t c) { fillRoundRect(x - r, y - r, 2 * r + 1, 2 * r + 1, r, c); }
  void fillTriangle(int x0, int y0, int x1, int y1, int x2, int y2, uint16_t c)
  {
    int top = min3(y0, y1, y2), end = -min3(-y0, -y1, -y2), left = min3(x0, x1, x2), right = -min3(-x0, -x1, -x2);
    for (int y = top; y <= end; y++) for (int x = left; x <= right; x++)
    {
      int a = side(x0, y0, x1, y1, x, y), b = side(x1, y1, x2, y2, x, y), d = side(x2, y2, x0, y0, x, y);
      if ((a >= 0 && b >= 0 && d >= 0) || (a <= 0 && b <= 0 && d <= 0)) fillRect(x, y, 1, 1, c);
    }
  }
  static int textWidth(const std::string &s, const GFXfont *f)
  {
    int w = 0;
    for (unsigned char ch : s) if (const GFXglyph *g = glyph(f, ch)) w += g->xAdvance;
    return w;
  }
  void drawText(const std::string &s, int x, int y, const GFXfont *f, uint16_t c, int datum)
  {
    int up = 0, down = 0;                                        // tallest and lowest letters of the font
    for (int ch = f->first; ch <= f->last; ch++)
    {
      const GFXglyph *g = glyph(f, ch);
      if (-g->yOffset > up) up = -g->yOffset;
      if (g->height + g->yOffset > down) down = g->height + g->yOffset;
    }
    if (datum == MC_DATUM) x -= textWidth(s, f) / 2;
    int base = y - (up + down) / 2 + up;
    for (unsigned char ch : s)
    {
      const GFXglyph *g = glyph(f, ch);
      if (!g) continue;
      const uint8_t *bits = f->bitmap + g->bitmapOffset;
      int n = 0;
      for (int j = 0; j < g->height; j++) for (int i = 0; i < g->width; i++, n++)
        if (bits[n / 8] & (0x80 >> (n % 8))) fillRect(x + g->xOffset + i, base + g->yOffset + j, 1, 1, c);
      x += g->xAdvance;
    }
  }

private:
  static const GFXglyph *glyph(const GFXfont *f, int ch) { return ch >= f->first && ch <= f->last ? f->glyph + ch - f->first : nullptr; }
  static int min3(int a, int b, int c) { return a < b ? (a < c ? a : c) : (b < c ? b : c); }
  static int side(int ax, int ay, int bx, int by, int x, int y) { return (bx - ax) * (y - ay) - (by - ay) * (x - ax); }
  static int inset(int j, int h, int r)                          // how far in a round corner starts in row j
  {
    int d = j < r ? r - j : j >= h - r ? j - (h - r - 1) : 0, s = r;
    if (!d) return 0;
    while (s > 0 && (s * s + d * d) > r * r) s--;
    return r - s;
  }
};
