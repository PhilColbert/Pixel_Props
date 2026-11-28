#include <stdint.h>
#include <Bitmap.h>

// Read a little-endian short word from a stream
template<typename T> inline uint16_t readShort(T &s)
{
  return (uint16_t)s.read() | (uint16_t)s.read() << 8;
}

// Read a little-endian long from a stream
template<typename T> inline uint32_t readLong(T &s)
{
  return (uint32_t)readShort(s) | (uint32_t)readShort(s) << 16;
}

enum BMP_Compression {
  BMP_NoCompression = 0,
  BMP_RLE8bpp = 1,
  BMP_RLE4bpp = 2,
  BMP_BITFIELDS = 3,
  // ... lots more methods that aren't supported :)
};

const uint8_t OFFS_DIB_HEADER = 0x0e;

// In order to support Progmem we have a wrapper class that implements the seek()
// and read() methods as inline. This allows the _displayBMP template to compile
// against a PROGMEM stored buffer, using the same source as for a BMP file object!
//
// Yes, this is kinda sorta hacky but it means we don't have separate
// code paths for PROGMEM vs SD stored BMPs. Plus we still have fast code paths for
// both.
#ifdef __AVR__
class _Progmem_wrapper {
  int base;
  int current;
public:
  inline _Progmem_wrapper(const uint8_t *base) : base((int)base),current((int)base) { }
  inline uint8_t read() { return pgm_read_byte(current++); }
  inline void read(void *buf, size_t len) {
    uint8_t *tbuf = (uint8_t *)buf;
    for(size_t i = 0; i < len; i++) // memcpy_PF not implemented in arduino's version of avrlibc
      *tbuf++ = pgm_read_byte(current++);
  }
  inline bool seek(uint32_t pos) { current=base+pos; return true; }
};
#else
// ARM version is the same, only we just treat the address like a const uint8_t*
//
// Because the ARM isn't Harvard arch this is a little inefficient, in that we're copying
// memory from one part of the address space to another sometimes. But it's not too bad as
// the implementation avoids this where possible to save RAM on the AVRs.
class _Progmem_wrapper {
  const uint8_t *base;
  const uint8_t *current;
public:
  inline _Progmem_wrapper(const uint8_t *base) : base(base),current(base) { }
  inline uint8_t read() { return *current++; }
  inline void read(void *buf, size_t len) { memcpy(buf, current, len); current += len; }
  inline bool seek(uint32_t pos) { current=base+pos; return true; }
};

#endif

BMP_Status Bitmap::load(File &source) {
  return _load(source);
}


BMP_Status Bitmap::load(const uint8_t *pgm_addr) {
  _Progmem_wrapper wrapper(pgm_addr);
  return _load(wrapper);
}

//REMOVED THE & IN FRONT OF THE READS.



template<typename SourceType> BMP_Status Bitmap::_load(SourceType &source)
{
  SourceType &f = source;
  f.seek(0);

  // File header, check magic number 'BM'
  if(f.read() != 'B' || f.read() != 'M')
  {
    return BMP_INVALID_FORMAT;
  }
  else{
    #ifdef HOOP_DEBUG
    Serial.println("Bitmap found and valid");
    #endif
  }
    

  // Read DIB header with image properties
  f.seek(OFFS_DIB_HEADER);
  uint16_t dib_headersize = readLong(f);
  //uint16_t width, height, bpp, compression;


  bool v2header = (dib_headersize == 12); // BMPv2 header, no compression, no additional options
  if(v2header) {
    width = readShort(f);
    height = readShort(f);
    if(readShort(f) != 1)
      return BMP_UNSUPPORTED_HEADER;
    bpp = readShort(f);
    compression = BMP_NoCompression;
  }
  else {
    width = readLong(f);
    height = readLong(f);
    if(readShort(f) != 1)
      return BMP_UNSUPPORTED_HEADER;
    bpp = readShort(f);
    compression = readLong(f);
  }

  // Verify image properties from header
  if(bpp > 24)
    return BMP_TOO_MANY_COLOURS;
  if(bpp != 1 && bpp != 4 && bpp != 8 && bpp != 16 && bpp != 24)
    return BMP_UNSUPPORTED_COLOURS;

  if(!(compression == BMP_NoCompression
       || (compression == BMP_BITFIELDS && bpp == 16))) {
    return BMP_COMPRESSION_NOT_SUPPORTED;
  }

  // In case of the bitfields option, determine the pixel format. We support RGB565 & RGB555 only
  rgb565 = true;
  if(compression == BMP_BITFIELDS) {
    f.seek(0x36);
    uint16_t b = readLong(f);
    uint16_t g = readLong(f);
    uint16_t r = readLong(f);
    if(r == 0x001f && g == 0x07e0 && b == 0xf800)
      rgb565 = true;
    else if(r != 0x001f && g != 0x03e0 && b != 0x7c00)
      return BMP_UNSUPPORTED_COLOURS; // Not RGB555 either
  }

  // Find the starting offset for the data in the first row
  f.seek(0x0a);
  data_offs = readLong(f);

  // Calculate the width in bits of each row (rounded up to nearest byte)
  row_bits = (width*bpp + 7) & ~7;
  // Calculate width in bytes (4-byte boundary aligned)
  row_bytes = (row_bits/8 + 3) & ~3;

#ifdef HOOP_DEBUG
    Serial.print(F("BPP: "));
    Serial.println(bpp);
    Serial.print(F("row_bits: "));
    Serial.println(row_bits);
    Serial.print(F("row_bytes: "));
    Serial.println(row_bytes);
    Serial.print(F("data_offs: "));
    Serial.println(data_offs);


#endif

  if(bpp < 16) {
   // return BMP_UNSUPPORTED_COLOURS;
    uint16_t palette_size = 1<<bpp;
 //   palette = (CRGB*)malloc(sizeof(CRGB)*palette_size);
    f.seek(OFFS_DIB_HEADER + dib_headersize);
    for(uint16_t i = 0; i < palette_size; i++) {
      uint8_t pal[4];
      f.read(pal, v2header ? 3 : 4);
      palette[i].blue = pal[0]; // >> 3;
      palette[i].green = pal[1]; // >> 2;
      palette[i].red = pal[2]; // >> 3;
    }
  }
  loaded = true;
  return BMP_OK;
}

void Bitmap::next() {
  #ifdef HOOP_DEBUG
   Serial.println("Not Freeing palette");
   #endif

 // free(palette);
  loaded = false;
  dragonFree(); // 2.7
}

void Bitmap::nextFree() {
  #ifdef HOOP_DEBUG
   Serial.println("Freeing palette ");
   #endif

//  free(palette);
  loaded = false;
  dragonFree(); // 2.7
}


void Bitmap::displayRow(File &source, uint8_t tick) {
 // Serial.println("Bitmap::displayRow:File");
  if (dragon) {                                            // 2.7
    if (!loaded) {                                         // 2.7
      if (load(source) != BMP_OK) { return; };             // 2.7
      dragonLoadFile(source);                              // 2.7
    }                                                      // 2.7
    dragonDraw(dragon_img);                                // 2.7
    return;                                                // 2.7
  }                                                        // 2.7
  if (!loaded) {
    if (load(source) != BMP_OK) { return; };
  }
 // Serial.println("Bitmap::displayRow File");
//  _Progmem_wrapper wrapper(pgm_addr);
  //Serial.println("Bitmap::displayRow end_return");
  return _displayRow(source, tick);
}

void Bitmap::displayRow(const uint8_t *pgm_addr, uint8_t tick) {
 // Serial.println("Bitmap::displayRow");
  if (dragon) {                                            // 2.7
    if (!loaded) {                                         // 2.7
      if (load(pgm_addr) != BMP_OK) { return; };           // 2.7
    }                                                      // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
    if (!dragon_quiet && !dragon_dbg_builtin_said) {                             // 2.7 once per pattern
      Serial.printf("Dragon: built-in image %d x %d, %d-bit\n", width, height, bpp); // 2.7
      dragon_dbg_builtin_said = true;                                            // 2.7
    }                                                                            // 2.7
#endif                                                                           // 2.7
    dragonDraw(pgm_addr);                                  // 2.7 built-in images are already in memory
    return;                                                // 2.7
  }                                                        // 2.7
  if (!loaded) {
    if (load(pgm_addr) != BMP_OK) { return; };
  }
 // Serial.println("Bitmap::displayRow progmem");
  _Progmem_wrapper wrapper(pgm_addr);
  //Serial.println("Bitmap::displayRow end_return");
  return _displayRow(wrapper, tick);
}

template<typename SourceType> void Bitmap::_displayRow(SourceType &source, uint8_t tick)
{
  SourceType &f = source;
  CRGB* pixels = FastLED.leds();
  int num_pixels = FastLED.size();

  uint16_t row = tick % height;
  

#ifdef HOOP_DEBUG_DISPLAY_ROW
    Serial.print(F("tick: "));
    Serial.println(tick);
    Serial.print(F("row: "));
    Serial.println(row);
    Serial.print(F("height: "));
    Serial.println(height);
    Serial.print(F("BPP: "));
    Serial.println(bpp);
#endif

  f.seek(data_offs + (row*row_bytes));

  if(bpp > 15) {
    if(bpp == 24) {
      for(uint16_t col = 0; col < width; col++) {
        CRGB px;
        px.blue = f.read();
        px.green = f.read();
        px.red = f.read();

        int r = (num_pixels/width) + 1;
        for (int i=0; i <r; i++) {
          if ((width*i)+col < num_pixels) { pixels[(width*i)+col] = px; };
        }

      }
    }
  }
  else if(bpp == 8) {
      uint8_t buf[width];
      f.read(buf, sizeof(buf));

      for(uint16_t col = 0; col < width; col++) {
        int r = (num_pixels/width) + 1;
        for (int i=0; i <r; i++) {
          if ((width*i)+col < num_pixels) { pixels[(width*i)+col] = palette[buf[col]]; };
        }
      }

    }
  else if(bpp == 4) {
    uint8_t buf[(width+1)/2];
    f.read(buf, sizeof(buf));
    for(uint16_t col = 0; col < width/2; col++) {
      CRGB px, px2;
      px = palette[buf[col] >> 4];
      px2 = palette[buf[col] & 0x0F];

      int r = (num_pixels/width) + 1;
      for (int i=0; i <r; i++) {
        if ((width*i)+(col*2) < num_pixels) { pixels[(width*i)+(col*2)] = px; };
        if ((width*i)+(col*2)+1 < num_pixels) { pixels[(width*i)+(col*2)+1] = px; };
      }
    }
    if(width % 2) { // Odd width, last pixel comes from here
      CRGB px;
      px = palette[buf[sizeof(buf)-1] >> 4];
    }
  }
  else if(bpp == 1) {
    const size_t row_bytes = (width+7)/8;
    uint8_t buf[row_bytes];
    f.read(buf, row_bytes);

    uint8_t bit = 1<<7;
    uint8_t* byte = buf;
    for(uint16_t col = 0; col < width; col++) {

      int r = (num_pixels/width) + 1;
      for (int i=0; i <r; i++) {
        const CRGB &c = *byte & bit ? palette[1] : palette[0];
        uint8_t p = (c.r || c.g || c.b) ? 1 : 0;  // same result as old FastLED
        if ((width*i)+col < num_pixels) { pixels[(width*i)+col] = CRGB(uint32_t(p)); };
      }

      bit >>= 1;
      if(bit == 0) {
        bit = 1<<7;
        byte++;
      }
    }

  }
  return;
};

// ===== Dragon staff (prop type 'd') full-circle image =====                    // 2.7
// The image is a square, top-down picture of the spinning disc, staff in the     // 2.7
// middle. Each frame, every spoke picks up the pixels that lie under its LEDs    // 2.7
// at its current angle, so the three spokes together draw the whole image.     // 2.7
// For now the angle turns at a fixed rate set by the speed command (y);         // 2.7
// the IMU will drive it later.                                                  // 2.7

extern int pattern_delay;                                                        // 2.7 speed set by y, in main.cpp

static float dragonRps()                                                         // 2.7
{                                                                                // 2.7
  static const int speeds[21] = {                                                // 2.7 slowest .. fastest
    PATTERN_DELAY_1,  PATTERN_DELAY_5,  PATTERN_DELAY_10, PATTERN_DELAY_15,      // 2.7
    PATTERN_DELAY_20, PATTERN_DELAY_25, PATTERN_DELAY_30, PATTERN_DELAY_35,      // 2.7
    PATTERN_DELAY_40, PATTERN_DELAY_45, PATTERN_DELAY_50, PATTERN_DELAY_55,      // 2.7
    PATTERN_DELAY_60, PATTERN_DELAY_65, PATTERN_DELAY_70, PATTERN_DELAY_75,      // 2.7
    PATTERN_DELAY_80, PATTERN_DELAY_85, PATTERN_DELAY_90, PATTERN_DELAY_95,      // 2.7
    PATTERN_DELAY_100 };                                                         // 2.7
  int step = 10;                                                                 // 2.7 middle speed if no match
  for (int k = 0; k < 21; k++) { if (pattern_delay == speeds[k]) { step = k; break; } } // 2.7
  return DRAGON_MIN_RPS + (DRAGON_MAX_RPS - DRAGON_MIN_RPS) * step / 20.0f;      // 2.7
}                                                                                // 2.7

void Bitmap::setDragon(CRGB *spoke1, CRGB *spoke2, CRGB *spoke3, int leds_per_spoke) // 2.7
{                                                                                // 2.7
  dragon_spoke[0] = spoke1;                                                      // 2.7
  dragon_spoke[1] = spoke2;                                                      // 2.7
  dragon_spoke[2] = spoke3;                                                      // 2.7
  dragon_leds = leds_per_spoke;                                                  // 2.7
  dragon = (spoke1 != nullptr && spoke2 != nullptr && spoke3 != nullptr && leds_per_spoke > 0); // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  Serial.printf("Dragon: mode %s, %d LEDs per spoke, hub gap %.1f LEDs\n", dragon ? "ON" : "OFF", leds_per_spoke, DRAGON_HUB_GAP); // 2.7
#endif                                                                           // 2.7
}                                                                                // 2.7

void Bitmap::dragonFree()                                                        // 2.7
{                                                                                // 2.7
  if (dragon_img != nullptr) { free(dragon_img); dragon_img = nullptr; }         // 2.7
  dragon_dbg_builtin_said = false;                                               // 2.7 next pattern may print again
}                                                                                // 2.7

// Copies the whole uploaded image into memory, so frames never wait on the file. // 2.7
void Bitmap::dragonLoadFile(File &source)                                        // 2.7
{                                                                                // 2.7
  dragonFree();                                                                  // 2.7
  size_t len = source.size();                                                    // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  Serial.printf("Dragon: loading uploaded image, file size %u bytes\n", (unsigned)len); // 2.7
#endif                                                                           // 2.7
  if (len == 0 || len > DRAGON_MAX_FILE) {                                       // 2.7
    Serial.printf("Dragon: image is %u bytes, too big to load\n", (unsigned)len); // 2.7
    return;                                                                      // 2.7
  }                                                                              // 2.7
  dragon_img = (uint8_t *)malloc(len);                                           // 2.7
  if (dragon_img == nullptr) { Serial.println("Dragon: no memory for image"); return; } // 2.7
  source.seek(0);                                                                // 2.7
  if (source.read(dragon_img, len) != len) {                                     // 2.7
    Serial.println("Dragon: image read failed");                                 // 2.7
    dragonFree();                                                                // 2.7
    return;                                                                      // 2.7
  }                                                                              // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  Serial.printf("Dragon: image loaded into memory, %u bytes, %d x %d, %d-bit\n", (unsigned)len, width, height, bpp); // 2.7
  if (width != height) Serial.println("Dragon: warning, image is not square");  // 2.7
  if (bpp != 8 && bpp != 4 && bpp != 24 && bpp != 1) Serial.println("Dragon: warning, this colour depth shows black"); // 2.7
#endif                                                                           // 2.7
}                                                                                // 2.7

// Colour of one image pixel. x left to right, y bottom to top (BMP row order).  // 2.7
CRGB Bitmap::dragonPixel(const uint8_t *img, int x, int y)                       // 2.7
{                                                                                // 2.7
  if (x < 0 || y < 0 || x >= width || y >= height) return CRGB::Black;          // 2.7
  const uint8_t *row = img + data_offs + (uint32_t)y * row_bytes;                // 2.7
  switch (bpp) {                                                                 // 2.7
    case 8:  return palette[row[x]];                                             // 2.7
    case 4:  return palette[(x & 1) ? (row[x >> 1] & 0x0F) : (row[x >> 1] >> 4)]; // 2.7
    case 24: return CRGB(row[x * 3 + 2], row[x * 3 + 1], row[x * 3]);            // 2.7 stored as B,G,R
    case 1:  return palette[(row[x >> 3] & (0x80 >> (x & 7))) ? 1 : 0];          // 2.7
    default: return CRGB::Black;                                                 // 2.7 16-bit not supported
  }                                                                              // 2.7
}                                                                                // 2.7

void Bitmap::dragonDraw(const uint8_t *img)                                      // 2.7
{                                                                                // 2.7
  // move the angle on by the time since the last frame                          // 2.7
  uint32_t now = micros();                                                       // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  if (dragon_dbg_end_us) dragon_dbg_other_us += now - dragon_dbg_end_us;         // 2.7 time spent outside drawing
#endif                                                                           // 2.7
  float dt = (now - dragon_last_us) / 1000000.0f;                                // 2.7
  if (dragon_last_us == 0 || dt > 0.5f) dt = 0;                                  // 2.7 first frame or after a pause
  dragon_last_us = now;                                                          // 2.7
  dragon_angle += dt * dragonRps() * 2.0f * PI;                                  // 2.7
  if (dragon_angle >= 2.0f * PI) dragon_angle = fmodf(dragon_angle, 2.0f * PI);  // 2.7

  if (img == nullptr) {                                                          // 2.7 image could not be loaded: spokes off
#ifdef DRAGON_DEBUG                                                              // 2.7
    if (millis() - dragon_dbg_ms >= DRAGON_DEBUG_MS) { Serial.println("Dragon: no image in memory, spokes off"); dragon_dbg_ms = millis(); } // 2.7
#endif                                                                           // 2.7
    for (int s = 0; s < DRAGON_SPOKES; s++)                                      // 2.7
      for (int i = 0; i < dragon_leds; i++) dragon_spoke[s][i] = CRGB::Black;    // 2.7
    return;                                                                      // 2.7
  }                                                                              // 2.7

  // centre of the image, and image pixels per LED spacing                       // 2.7
  float cx = (width - 1) * 0.5f;                                                 // 2.7
  float cy = (height - 1) * 0.5f;                                                // 2.7
  float half = (width < height ? width : height) * 0.5f;                         // 2.7
  float scale = half / (DRAGON_HUB_GAP + dragon_leds);                           // 2.7

  for (int s = 0; s < DRAGON_SPOKES; s++) {                                      // 2.7
    float a = dragon_angle + s * (2.0f * PI / DRAGON_SPOKES)                     // 2.7 spoke angle
              + DRAGON_IMAGE_ROTATION * PI / 180.0f;                             // 2.7 undo the app's turn
    float c = cosf(a), sn = sinf(a);                                             // 2.7
    for (int i = 0; i < dragon_leds; i++) {                                      // 2.7 LED 0 is at the hub end
      float r = (DRAGON_HUB_GAP + i) * scale;                                    // 2.7
      int x = (int)lroundf(cx + r * c);                                          // 2.7
      int y = (int)lroundf(cy + r * sn);                                         // 2.7
      dragon_spoke[s][i] = dragonPixel(img, x, y);                               // 2.7
    }                                                                            // 2.7
  }                                                                              // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  if (dragon_quiet) return;                                                      // 2.7 speed test running
  dragon_dbg_frames++;                                                           // 2.7
  dragon_dbg_draw_us += micros() - now;                                          // 2.7 time spent drawing this frame
  uint32_t ms = millis();                                                        // 2.7
  if (ms - dragon_dbg_ms >= DRAGON_DEBUG_MS) {                                   // 2.7
    float secs = (ms - dragon_dbg_ms) / 1000.0f;                                 // 2.7
    Serial.printf("Dragon: angle %5.1f deg, %.2f turns/s, %.0f frames/s, image %dx%d %d-bit, scale %.2f\n", // 2.7
      dragon_angle * 180.0f / PI, dragonRps(), dragon_dbg_ms ? dragon_dbg_frames / secs : 0.0f, width, height, bpp, scale); // 2.7
    int mid = dragon_leds / 2, last = dragon_leds - 1;                           // 2.7
    for (int s = 0; s < DRAGON_SPOKES; s++) {                                    // 2.7 hub, middle and tip LED colours
      CRGB a = dragon_spoke[s][0], b = dragon_spoke[s][mid], c = dragon_spoke[s][last]; // 2.7
      Serial.printf("  spoke %d at %5.1f deg: LED0 %02X%02X%02X  LED%d %02X%02X%02X  LED%d %02X%02X%02X\n", // 2.7
        s + 1, fmodf(dragon_angle + s * (2.0f * PI / DRAGON_SPOKES), 2.0f * PI) * 180.0f / PI, // 2.7
        a.r, a.g, a.b, mid, b.r, b.g, b.b, last, c.r, c.g, c.b);                 // 2.7
    }                                                                            // 2.7
    if (dragon_dbg_frames) Serial.printf("  per frame: draw %lu us, show + loop %lu us\n", // 2.7
      (unsigned long)(dragon_dbg_draw_us / dragon_dbg_frames), (unsigned long)(dragon_dbg_other_us / dragon_dbg_frames)); // 2.7
    dragon_dbg_draw_us = 0;                                                      // 2.7
    dragon_dbg_other_us = 0;                                                     // 2.7
    dragon_dbg_ms = ms;                                                          // 2.7
    dragon_dbg_frames = 0;                                                       // 2.7
  }                                                                              // 2.7
  dragon_dbg_end_us = micros();                                                  // 2.7 after printing, so printing is not counted
#endif                                                                           // 2.7
}                                                                                // 2.7

// Speed test: builds a 71 x 71 8-bit rainbow image in memory (no file), then times  // 2.7
// drawing + sending, drawing only, and sending only, and prints the results.         // 2.7
static void put16(uint8_t *p, uint16_t v) { p[0] = v; p[1] = v >> 8; }          // 2.7
static void put32(uint8_t *p, uint32_t v) { put16(p, v); put16(p + 2, v >> 16); } // 2.7

void Bitmap::dragonSpeedTest()                                                   // 2.7
{                                                                                // 2.7
#ifdef DRAGON_SPEED_TEST                                                         // 2.7
  if (!dragon) return;                                                           // 2.7
  const int W = 71, H = 71, RB = 72;                                             // 2.7 rows padded to 4 bytes
  const uint32_t off = 54 + 256 * 4, len = off + RB * H;                         // 2.7
  uint8_t *b = (uint8_t *)calloc(len, 1);                                        // 2.7
  if (b == nullptr) { Serial.println("Dragon speed test: no memory"); return; }  // 2.7
  b[0] = 'B'; b[1] = 'M'; put32(b + 2, len); put32(b + 10, off);                 // 2.7 file header
  put32(b + 14, 40); put32(b + 18, W); put32(b + 22, H); put16(b + 26, 1);       // 2.7 info header
  put16(b + 28, 8); put32(b + 30, 0); put32(b + 34, RB * H); put32(b + 46, 256); // 2.7 8-bit, no compression
  for (int i = 0; i < 256; i++) {                                                // 2.7 rainbow palette
    CRGB c = CHSV(i, 255, 255);                                                  // 2.7
    b[54 + i * 4] = c.b; b[55 + i * 4] = c.g; b[56 + i * 4] = c.r;               // 2.7
  }                                                                              // 2.7
  for (int y = 0; y < H; y++)                                                    // 2.7 colour by angle round the centre
    for (int x = 0; x < W; x++)                                                  // 2.7
      b[off + y * RB + x] = (uint8_t)((atan2f(y - 35.0f, x - 35.0f) + PI) * 128.0f / PI); // 2.7

  next();                                                                        // 2.7 forget any current image
  dragon_quiet = true;                                                           // 2.7
  Serial.println("Dragon speed test: image built in memory, 71 x 71 8-bit");    // 2.7

  uint32_t frames = 0, draw_us = 0, show_us = 0, t0 = millis();                  // 2.7 1. draw + send, 2 seconds
  while (millis() - t0 < 2000) {                                                 // 2.7
    uint32_t a = micros(); displayRow(b, 0);                                     // 2.7
    uint32_t c = micros(); FastLED.show();                                       // 2.7
    uint32_t d = micros(); draw_us += c - a; show_us += d - c; frames++;         // 2.7
  }                                                                              // 2.7
  Serial.printf("Dragon speed test: draw + send   %lu frames/s (draw %lu us, send %lu us per frame)\n", // 2.7
    (unsigned long)(frames / 2), (unsigned long)(draw_us / frames), (unsigned long)(show_us / frames)); // 2.7

  frames = 0; t0 = millis(); uint32_t a0 = micros();                             // 2.7 2. draw only, 1 second
  while (millis() - t0 < 1000) { displayRow(b, 0); frames++; }                   // 2.7
  uint32_t el = micros() - a0;                                                   // 2.7
  Serial.printf("Dragon speed test: draw only     %lu frames/s (%lu us per frame)\n", // 2.7
    (unsigned long)((uint64_t)frames * 1000000 / el), (unsigned long)(el / frames)); // 2.7

  frames = 0; t0 = millis(); a0 = micros();                                      // 2.7 3. send only, 1 second
  while (millis() - t0 < 1000) { FastLED.show(); frames++; }                     // 2.7
  el = micros() - a0;                                                            // 2.7
  Serial.printf("Dragon speed test: send only     %lu frames/s (%lu us per frame)\n", // 2.7
    (unsigned long)((uint64_t)frames * 1000000 / el), (unsigned long)(el / frames)); // 2.7

  dragon_quiet = false;                                                          // 2.7
  next();                                                                        // 2.7 the test image is not kept
  free(b);                                                                       // 2.7
  for (int s = 0; s < DRAGON_SPOKES; s++)                                        // 2.7 spokes off
    for (int i = 0; i < dragon_leds; i++) dragon_spoke[s][i] = CRGB::Black;      // 2.7
  FastLED.show();                                                                // 2.7
#endif                                                                           // 2.7
}                                                                                // 2.7
