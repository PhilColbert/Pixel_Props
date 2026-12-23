#include <stdint.h>
#include <Bitmap.h>
#include <esp_heap_caps.h> // 2.7 free-memory checks for the RAM copy of a picture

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

// 2.7 Reads a picture's pixel rows from its RAM copy. seek() takes the same file
// 2.7 offsets as the file (data_offs + row * row_bytes), so _displayRow is unchanged.
class _Ram_wrapper {                                                              // 2.7
  const uint8_t *base;                                                            // 2.7 RAM copy, starts at file offset data_offs
  uint32_t first;                                                                 // 2.7 = data_offs
  const uint8_t *current;                                                         // 2.7
public:                                                                           // 2.7
  inline _Ram_wrapper(const uint8_t *b, uint32_t off) : base(b), first(off), current(b) { } // 2.7
  inline uint8_t read() { return *current++; }                                    // 2.7
  inline void read(void *buf, size_t len) { memcpy(buf, current, len); current += len; } // 2.7
  inline bool seek(uint32_t pos) { current = base + (pos - first); return true; } // 2.7
};                                                                                // 2.7

BMP_Status Bitmap::load(File &source) {
  ramFree(); // 2.7 a new picture: drop the last one's RAM copy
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
    if (palette_size > 256) palette_size = 256; // 2.7 never read past the end of palette[256] (odd colour depths)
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
  just_loaded = true; // 2.7 main.cpp reports the picture's size once
  return BMP_OK;
}

void Bitmap::next() {
  fail_said = false;                                                                 // 2.7 2.7.023 a new picture may report again
  #ifdef HOOP_DEBUG
   Serial.println("Not Freeing palette");
   #endif

 // free(palette);
  loaded = false;
  dragonFree(); // 2.7
}

void Bitmap::nextFree() {
  fail_said = false;                                                                 // 2.7 2.7.023 a new picture may report again
  #ifdef HOOP_DEBUG
   Serial.println("Freeing palette ");
   #endif

//  free(palette);
  loaded = false;
  dragonFree(); // 2.7
  ramFree(); // 2.7
}


void Bitmap::failNote(File &source, uint8_t why)                                     // 2.7 2.7.023 once per picture: what is wrong with the file, for the diagnostics screen
{                                                                                    // 2.7
  if (fail_said) return;                                                             // 2.7
  fail_said = true;                                                                  // 2.7
  fail_why = why;                                                                    // 2.7
  fail_len = source.size();                                                          // 2.7
  for (int i = 0; i < 4; i++) fail_start[i] = 0;                                     // 2.7
  source.seek(0);                                                                    // 2.7
  source.read(fail_start, 4);                                                        // 2.7
  fail_new = true;                                                                   // 2.7
}                                                                                    // 2.7
void Bitmap::displayRow(File &source, uint32_t tick) { // 2.7 was uint8_t tick
 // Serial.println("Bitmap::displayRow:File");
  if (dragon) {                                            // 2.7
    if (!loaded) {                                         // 2.7
      BMP_Status st = load(source);                        // 2.7 status kept for the diagnostics
      dragon_pic++;                                        // 2.7 2.7.028
      if (st == BMP_OK && !dragonAnimStart(source)) dragonLoadFile(source); // 2.7 animation, else the whole image into memory
#ifdef DRAGON_DIAG                                         // 2.7
      if (!dragon_diag_said) { dragonDiag(source, st); dragon_diag_said = true; } // 2.7 once per pattern
#endif                                                     // 2.7
      if (st != BMP_OK) failNote(source, st);                                        // 2.7 2.7.023
      else if (!dragon_anim && dragon_img == nullptr) failNote(source, 100);         // 2.7 2.7.023 header fine, but nothing to draw
      if (st != BMP_OK) { return; };                       // 2.7
    }                                                      // 2.7
    if (dragon_anim) {                                     // 2.7 animation: load the next frame a piece at a time
      dragonAnimStep(source);                              // 2.7
      dragonDraw(dragon_anim_buf[0]);                      // 2.7
    } else                                                 // 2.7
    dragonDraw(dragon_img);                                // 2.7
    return;                                                // 2.7
  }                                                        // 2.7
  if (!loaded) {
    BMP_Status st = load(source);                                                    // 2.7 2.7.023 status kept for the diagnostics screen
    if (st != BMP_OK) { failNote(source, st); return; }                              // 2.7 2.7.023
    ramFill(source); // 2.7 whole picture into RAM if there is room (2.7.010)
  }
  if (ram_img) { _Ram_wrapper w(ram_img, data_offs); return _displayRow(w, tick); } // 2.7 from RAM: no flash read per column (flash refills every 4 KB left a gap)
 // Serial.println("Bitmap::displayRow File");
//  _Progmem_wrapper wrapper(pgm_addr);
  //Serial.println("Bitmap::displayRow end_return");
  return _displayRow(source, tick);
}

void Bitmap::displayRow(const uint8_t *pgm_addr, uint32_t tick) { // 2.7 was uint8_t tick
 // Serial.println("Bitmap::displayRow");
  if (dragon) {                                            // 2.7
    if (!loaded) {                                         // 2.7
      if (load(pgm_addr) != BMP_OK) { return; };           // 2.7
      dragon_pic++;                                        // 2.7 2.7.028
    }                                                      // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
    if (!dragon_dbg_builtin_said) {                                              // 2.7 once per pattern (speed test check removed)
      Serial.printf("Dragon: built-in image %d x %d, %d-bit\n", width, height, bpp); // 2.7
      dragon_dbg_builtin_said = true;                                            // 2.7
    }                                                                            // 2.7
#endif                                                                           // 2.7
    dragon_pix_offs = data_offs;                           // 2.7 whole image in memory
    dragon_h = height;                                     // 2.7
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

template<typename SourceType> void Bitmap::_displayRow(SourceType &source, uint32_t tick) // 2.7 was uint8_t tick: row = tick % height now right for any length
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

volatile float dragon_gyro_rps = 0;                                              // 2.7
volatile bool dragon_gyro_ok = false;                                            // 2.7
volatile float dragon_used_rps = 0, dragon_used_deg = 0;                             // 2.7 2.7.012 report only, see Bitmap.h
volatile uint32_t dragon_draws = 0;                                                  // 2.7 2.7.012
bool dragon_up_set = false;                                                          // 2.7 2.7.016 see Bitmap.h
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

void Bitmap::setDragon(CRGB *spoke1, CRGB *spoke2, CRGB *spoke3, CRGB *spoke4, int leds_per_spoke) // 2.7
{                                                                                // 2.7
  dragon_spoke[0] = spoke1;                                                      // 2.7
  dragon_spoke[1] = spoke2;                                                      // 2.7
  dragon_spoke[2] = spoke3;                                                      // 2.7
  dragon_spoke[3] = spoke4;                                                      // 2.7 2.7.037 only used with 4 spokes
  dragon_leds = leds_per_spoke;                                                  // 2.7
  dragon = (spoke1 != nullptr && spoke2 != nullptr && spoke3 != nullptr && (dragon_spokes < 4 || spoke4 != nullptr) && leds_per_spoke > 0); // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  Serial.printf("Dragon: mode %s, %d LEDs per spoke, hub gap %.1f LEDs\n", dragon ? "ON" : "OFF", leds_per_spoke, dragon_hub_gap); // 2.7
#endif                                                                           // 2.7
}                                                                                // 2.7

void Bitmap::dragonFree()                                                        // 2.7
{                                                                                // 2.7
  if (dragon_img != nullptr) { free(dragon_img); dragon_img = nullptr; }         // 2.7
  for (int k = 0; k < 2; k++)                                                    // 2.7 animation buffers
    if (dragon_anim_buf[k] != nullptr) { free(dragon_anim_buf[k]); dragon_anim_buf[k] = nullptr; } // 2.7
  dragon_anim = false;                                                           // 2.7
  dragon_fire = false;                                                               // 2.7 2.7.027
  dragon_dbg_builtin_said = false;                                               // 2.7 next pattern may print again
  dragon_diag_said = false;                                                      // 2.7 next pattern prints its diagnostics
}                                                                                // 2.7
#ifdef DRAGON_DIAG                                                               // 2.7
// Printed once when an uploaded image starts in dragon mode. Ends with a        // 2.7
// RESULT line saying whether it should show, and if not, why.                   // 2.7
void Bitmap::dragonDiag(File &source, BMP_Status st)                             // 2.7
{                                                                                // 2.7
  static const char *why[] = { "OK", "not a BMP file (no 'BM' at start)",       // 2.7
    "unusual BMP header (not v2/v3)", "32-bit colour, not supported",           // 2.7
    "compressed (RLE) BMP, not supported", "unsupported colour format",         // 2.7
    "crop outside image" };                                                      // 2.7
  uint32_t len = source.size();                                                  // 2.7
  Serial.println("Dragon diag: ------------------------------------------");     // 2.7
  Serial.printf("Dragon diag: file %s, %u bytes\n", source.name(), (unsigned)len); // 2.7
  Serial.printf("Dragon diag: header %s\n", (st <= 6) ? why[st] : "unknown error"); // 2.7
  if (st != BMP_INVALID_FORMAT && st != BMP_UNSUPPORTED_HEADER) {               // 2.7 size and depth were read
    Serial.printf("Dragon diag: %u x %u, %u-bit, compression %u%s\n", width, height, bpp, compression, // 2.7
                  (width == height) ? ", square" : ", NOT square (only the centre square is used)"); // 2.7
    if (height > 4000) Serial.println("Dragon diag: height looks wrong - probably a top-down BMP, not supported"); // 2.7
  }                                                                              // 2.7
  uint32_t need = 0;                                                             // 2.7
  if (st == BMP_OK) {                                                            // 2.7
    need = data_offs + (uint32_t)row_bytes * height;                             // 2.7 bytes the pixels need
    Serial.printf("Dragon diag: pixel data starts at %u, %u bytes a row, needs %u bytes, file has %u\n", // 2.7
                  (unsigned)data_offs, (unsigned)row_bytes, (unsigned)need, (unsigned)len); // 2.7
  }                                                                              // 2.7
  Serial.printf("Dragon diag: memory free %u, largest block %u, image limit %u\n", // 2.7
                (unsigned)ESP.getFreeHeap(), (unsigned)ESP.getMaxAllocHeap(), (unsigned)DRAGON_MAX_FILE); // 2.7
  if (st == BMP_OK && dragon_anim)                                               // 2.7
    Serial.printf("Dragon diag: animation, %u frames, %u ms each, 2 frame buffers of %u bytes\n", // 2.7
                  dragon_anim_frames, dragon_anim_ms, (unsigned)dragon_anim_frame_bytes); // 2.7
  else if (st == BMP_OK)                                                         // 2.7 was: if (st == BMP_OK)
    Serial.printf("Dragon diag: copy into memory %s\n", dragon_img ? "OK" : "FAILED"); // 2.7

  // verdict                                                                     // 2.7
  if (st != BMP_OK)                                                              // 2.7
    Serial.printf("Dragon diag: RESULT NOT SHOWN - %s (spokes are not updated)\n", (st <= 6) ? why[st] : "unknown error"); // 2.7
  else if (dragon_anim)                              Serial.println("Dragon diag: RESULT SHOULD SHOW (animation)"); // 2.7
  else if (dragon_img == nullptr) {                                              // 2.7
    if (len == 0)                                    Serial.println("Dragon diag: RESULT BLACK - file is empty (upload failed?)"); // 2.7
    else if (len > DRAGON_MAX_FILE)                  Serial.printf("Dragon diag: RESULT BLACK - file is %u bytes, over the %u limit\n", (unsigned)len, (unsigned)DRAGON_MAX_FILE); // 2.7
    else if (ESP.getMaxAllocHeap() < len)            Serial.println("Dragon diag: RESULT BLACK - not enough free memory in one block"); // 2.7
    else                                             Serial.println("Dragon diag: RESULT BLACK - reading the file failed"); // 2.7
  }                                                                              // 2.7
  else if (bpp == 16)                                Serial.println("Dragon diag: RESULT BLACK - 16-bit colour is not supported in dragon mode"); // 2.7
  else if (need > len)                               Serial.printf("Dragon diag: RESULT FAULTY - file is %u bytes short (upload incomplete?)\n", (unsigned)(need - len)); // 2.7
  else                                               Serial.println("Dragon diag: RESULT SHOULD SHOW"); // 2.7
  Serial.println("Dragon diag: ------------------------------------------");     // 2.7
}                                                                                // 2.7
#endif                                                                           // 2.7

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
  dragon_pix_offs = data_offs;                                                   // 2.7 whole file in memory: pixels start at data_offs
  dragon_h = height;                                                             // 2.7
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

// Animation check, once when the pattern starts. A dragon image is played as an   // 2.7
// animation when its height is N whole frames (N >= 2) of width x width and the   // 2.7
// file header's bytes 8-9 say N. Bytes 6-7 are the frame time in ms. Reads        // 2.7
// frame 0 straight away; the rest are read a piece at a time while playing.      // 2.7
bool Bitmap::dragonAnimStart(File &source)                                       // 2.7
{                                                                                // 2.7
  dragonFree();                                                                  // 2.7
  if (width == 0 || height < 2 * width || height % width != 0) return false;     // 2.7 not N whole square frames
  uint8_t hb[4];                                                                 // 2.7
  source.seek(6);                                                                // 2.7
  if (source.read(hb, 4) != 4) return false;                                     // 2.7
  uint16_t ms = hb[0] | (hb[1] << 8), count = hb[2] | (hb[3] << 8);              // 2.7
  uint16_t n = height / width;                                                   // 2.7
  if (count != n) return false;                                                  // 2.7 not marked as an animation: a normal image
  uint32_t fb = (uint32_t)row_bytes * width;                                     // 2.7 bytes in one frame
  uint32_t len = source.size();                                                  // 2.7
  if (len < data_offs + fb) return false;                                        // 2.7 not even one whole frame
  uint16_t whole = (len - data_offs) / fb;                                       // 2.7 frames actually in the file
  if (whole < n) {                                                               // 2.7
    Serial.printf("Dragon: animation file is short, playing %u of %u frames\n", whole, n); // 2.7
    n = whole;                                                                   // 2.7
  }                                                                              // 2.7
  dragon_anim_buf[0] = (uint8_t *)malloc(fb);                                    // 2.7
  dragon_anim_buf[1] = (uint8_t *)malloc(fb);                                    // 2.7
  if (!dragon_anim_buf[0] || !dragon_anim_buf[1]) {                              // 2.7
    Serial.println("Dragon: no memory for animation frames");                    // 2.7
    dragonFree();                                                                // 2.7 spokes go black
    return true;                                                                 // 2.7 still an animation: don't load it whole
  }                                                                              // 2.7
  bool fire = false;                                                                 // 2.7 2.7.027 a fire file holds FIRE in the unused "important colours" field
  if (bpp == 8)                                                                      // 2.7
  {                                                                                  // 2.7
    source.seek(50);                                                                 // 2.7
    fire = (source.read(hb, 4) == 4 && hb[0] == 'F' && hb[1] == 'I' && hb[2] == 'R' && hb[3] == 'E'); // 2.7
  }                                                                                  // 2.7
  source.seek(data_offs);                                                        // 2.7 frame 0
  if (source.read(dragon_anim_buf[0], fb) != fb) {                               // 2.7
    Serial.println("Dragon: animation read failed");                             // 2.7
    dragonFree();                                                                // 2.7
    return true;                                                                 // 2.7
  }                                                                              // 2.7
  dragon_anim = true;                                                            // 2.7
  dragon_fire = dragon_fire_fresh = fire;                                            // 2.7 2.7.027
  dragon_anim_frames = n;                                                        // 2.7
  dragon_anim_ms = (ms >= 20) ? ms : DRAGON_ANIM_MS_DEFAULT;                     // 2.7
  dragon_anim_frame_bytes = fb;                                                  // 2.7
  dragon_pix_offs = 0;                                                           // 2.7 a frame buffer holds pixels only
  dragon_h = width;                                                              // 2.7 one square frame
  dragon_anim_next = (n > 1) ? 1 : 0;                                            // 2.7
  dragon_anim_got = 0;                                                           // 2.7
  dragon_anim_due_ms = millis() + dragon_anim_ms;                                // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  Serial.printf("Dragon: animation, %u frames of %dx%d, %u ms each, %u bytes a frame\n", // 2.7
                n, width, width, dragon_anim_ms, (unsigned)fb);                  // 2.7
#endif                                                                           // 2.7
  return true;                                                                   // 2.7
}                                                                                // 2.7
// Each redraw: read one piece of the next frame; once it is all loaded and its   // 2.7
// time has come, swap the buffers so it is shown.                                // 2.7
void Bitmap::dragonAnimStep(File &source)                                        // 2.7
{                                                                                // 2.7
  if (!dragon_anim || dragon_anim_frames < 2) return;                            // 2.7
  if (dragon_anim_got < dragon_anim_frame_bytes) {                               // 2.7 still loading
    if (dragon_anim_got == 0)                                                    // 2.7 start of the frame
      source.seek(data_offs + (uint32_t)dragon_anim_next * dragon_anim_frame_bytes); // 2.7
    uint32_t want = dragon_anim_frame_bytes - dragon_anim_got;                   // 2.7
    if (want > DRAGON_ANIM_PIECE) want = DRAGON_ANIM_PIECE;                      // 2.7
    int got = source.read(dragon_anim_buf[1] + dragon_anim_got, want);           // 2.7
    if (got <= 0) { dragon_anim_got = 0; return; }                               // 2.7 read failed: try this frame again
    dragon_anim_got += got;                                                      // 2.7
    return;                                                                      // 2.7 one piece per redraw
  }                                                                              // 2.7
  uint32_t now = millis();                                                       // 2.7
  if ((int32_t)(now - dragon_anim_due_ms) < 0) return;                           // 2.7 not time yet
  uint8_t *t = dragon_anim_buf[0];                                               // 2.7 swap: show the loaded frame
  dragon_anim_buf[0] = dragon_anim_buf[1];                                       // 2.7
  dragon_anim_buf[1] = t;                                                        // 2.7
  dragon_anim_next = (dragon_anim_next + 1) % dragon_anim_frames;                // 2.7
  dragon_anim_got = 0;                                                           // 2.7
  int ms = dragon_anim_ms;                                                       // 2.7 2.7.030 time this frame is shown
  if (dragon_fire) { ms = ms * 100 / constrain(fire_rate, 25, 300); if (ms < 20) ms = 20; } // 2.7 2.7.030 Fire Dragon: its own speed
  dragon_anim_due_ms += ms;                                                      // 2.7 steady timing (2.7.030: was dragon_anim_ms, 3 places)
  if ((int32_t)(now - dragon_anim_due_ms) > ms)                                  // 2.7 far behind (e.g. after a pause)
    dragon_anim_due_ms = now + ms;                                               // 2.7
}                                                                                // 2.7
// Colour of one image pixel. x left to right, y bottom to top (BMP row order).  // 2.7
CRGB Bitmap::dragonPixel(const uint8_t *img, int x, int y)                       // 2.7
{                                                                                // 2.7
  if (x < 0 || y < 0 || x >= width || y >= dragon_h) return CRGB::Black;        // 2.7 was height
  const uint8_t *row = img + dragon_pix_offs + (uint32_t)y * row_bytes;          // 2.7 was data_offs
  switch (bpp) {                                                                 // 2.7
    case 8:  return dragon_pal[row[x]];                                          // 2.7 2.7.028 was palette
    case 4:  return dragon_pal[(x & 1) ? (row[x >> 1] & 0x0F) : (row[x >> 1] >> 4)]; // 2.7
    case 24: {                                                                   // 2.7 2.7.028 no colour table: each pixel's colour is changed
      CRGB c(row[x * 3 + 2], row[x * 3 + 1], row[x * 3]);                        // 2.7 stored as B,G,R
      return dragon_tint ? lab_dragon_colour(c) : c;                             // 2.7
    }                                                                            // 2.7
    case 1:  return dragon_pal[(row[x >> 3] & (0x80 >> (x & 7))) ? 1 : 0];          // 2.7
    default: return CRGB::Black;                                                 // 2.7 16-bit not supported
  }                                                                              // 2.7
}                                                                                // 2.7
// 2.7.027 Fire Dragon. Each pixel's colour number is its heat (0 = black, 255 = hottest), so // 2.7
// the whole animation is recoloured by rewriting palette[256]. Written by the app chat. // 2.7
FireCol fire_col[4] = { {20,100,0}, {120,100,10}, {215,100,20}, {290,100,30} };      // 2.7
int  fire_n = 4;                                                                     // 2.7
int  fire_rate = 100;                                                                // 2.7 2.7.030 *fd rate
bool fire_spin = false;                                                              // 2.7
static float fire_hue = 20, fire_sat = 100;                                          // 2.7 shown now; they glide to the chosen colour
static int  fire_pick = 0;                                                           // 2.7
static void fire_hsv(float h, float s, float v, uint8_t *r, uint8_t *g, uint8_t *b)  // 2.7
{                                                                                    // 2.7 plain HSV, the same sums as the app's preview (not FastLED's "rainbow" hues)
  h = fmodf(h, 360.0f); if (h < 0) h += 360.0f;                                      // 2.7
  float c = v * s, x = c * (1 - fabsf(fmodf(h / 60.0f, 2.0f) - 1)), m = v - c, R = 0, G = 0, B = 0; // 2.7
  switch ((int)(h / 60.0f)) { case 0: R=c; G=x; break; case 1: R=x; G=c; break; case 2: G=c; B=x; break; // 2.7
                              case 3: G=x; B=c; break; case 4: R=x; B=c; break; default: R=c; B=x; } // 2.7
  *r = lroundf((R + m) * 255); *g = lroundf((G + m) * 255); *b = lroundf((B + m) * 255); // 2.7
}                                                                                    // 2.7
static void fire_palette(CRGB *pal, float hue, float sat)                            // 2.7 entry 0 = black, 255 = hottest
{                                                                                    // 2.7
  static const float at[7]  = { 0, 0.10f, 0.30f, 0.52f, 0.74f, 0.92f, 1 };           // 2.7
  static const float off[7] = { -23, -23, -18, 0, 16, 29, 32 };                      // 2.7 hot parts lean to a brighter hue
  static const float st[7]  = { 1, 1, 1, 1, 1, 0.85f, 0.42f };                       // 2.7
  static const float val[7] = { 0, 0.35f, 0.84f, 1, 1, 1, 1 };                       // 2.7
  float lean = sinf(hue * 3.0f * (float)M_PI / 180.0f);                              // 2.7
  for (int i = 0, k = 0; i < 256; i++) {                                             // 2.7
    float p = i / 255.0f;                                                            // 2.7
    while (k < 5 && p > at[k + 1]) k++;                                              // 2.7
    float t = (p - at[k]) / (at[k + 1] - at[k]);                                     // 2.7
    fire_hsv(hue + lean * (off[k] + (off[k + 1] - off[k]) * t), (st[k] + (st[k + 1] - st[k]) * t) * sat / 100.0f, // 2.7
             val[k] + (val[k + 1] - val[k]) * t, &pal[i].r, &pal[i].g, &pal[i].b);   // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
static bool fire_step(CRGB *pal, float rps, float dt, bool fresh)                    // 2.7 once per drawn frame; true = colours rebuilt
{                                                                                    // 2.7
  static float speed = 0, last_h = -999, last_s = -999, wait = 0;                    // 2.7
  rps = fabsf(rps);                                                                  // 2.7
  if (fresh) { speed = rps; last_h = -999; }                                         // 2.7
  if (dt > 0.1f) dt = 0.1f;                                                          // 2.7
  speed += (rps - speed) * (1 - expf(-dt / 0.15f));                                  // 2.7 smooth the gyro a little
  int n = constrain(fire_n, 1, 4), best = 0;                                         // 2.7
  if (fire_pick >= n) fire_pick = 0;                                                 // 2.7
  for (int i = 1; i < n; i++) {                                                      // 2.7 highest start speed reached
    float from = fire_col[i].from / 10.0f - (i == fire_pick ? 0.15f : 0);            // 2.7 0.15 slack: no flicking at the edge
    if (speed >= from && fire_col[i].from >= fire_col[best].from) best = i;          // 2.7
  }                                                                                  // 2.7
  fire_pick = best;                                                                  // 2.7
  float d = fmodf(fire_col[best].hue - fire_hue + 540.0f, 360.0f) - 180.0f;          // 2.7 shortest way round the colours
  float k = fresh ? 1 : 1 - expf(-dt / 0.25f);                                       // 2.7 most of the way in half a second
  fire_hue = fmodf(fire_hue + d * k + 360.0f, 360.0f);                               // 2.7
  fire_sat += (fire_col[best].sat - fire_sat) * k;                                   // 2.7
  wait += dt;                                                                        // 2.7
  if (!fresh && (wait < 0.02f || (fabsf(fire_hue - last_h) < 0.5f && fabsf(fire_sat - last_s) < 0.5f))) return false; // 2.7
  wait = 0; last_h = fire_hue; last_s = fire_sat;                                    // 2.7
  fire_palette(pal, fire_hue, fire_sat);                                             // 2.7
  return true;                                                                       // 2.7
}                                                                                    // 2.7

void Bitmap::dragonDraw(const uint8_t *img)                                      // 2.7
{                                                                                // 2.7
  // move the angle on by the time since the last frame                          // 2.7
  uint32_t now = micros();                                                       // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  if (dragon_dbg_end_us) dragon_dbg_other_us += now - dragon_dbg_end_us;         // 2.7 time spent outside drawing
#endif                                                                           // 2.7
  float dt = (now - dragon_last_us) / 1000000.0f;                                // 2.7
  if (dragon_last_us == 0 || dt > ((dragon_up_set && dragon_gyro_ok) ? 3.0f : 0.5f)) dt = 0; // 2.7 2.7.016 upright set: keep turning through the gap between pictures (was always 0.5); first frame or after a pause
  dragon_last_us = now;                                                          // 2.7
  float rps = dragon_gyro_ok ? dragon_gyro_rps : dragonRps();                    // 2.7 the real spin from the gyro, else the slider's guess
  dragon_angle += dt * rps * 2.0f * PI;                                          // 2.7 was dragonRps()
  if (dragon_angle >= 2.0f * PI) dragon_angle = fmodf(dragon_angle, 2.0f * PI);  // 2.7
  if (dragon_angle < 0) dragon_angle = 2.0f * PI + fmodf(dragon_angle, 2.0f * PI); // 2.7 spinning the other way
  dragon_used_rps = rps; dragon_used_deg = dragon_angle * 180.0f / PI; dragon_draws = dragon_draws + 1; // 2.7 2.7.012 for the Bluetooth report, nothing is changed
  lab_dragon_tick();                                                                 // 2.7 2.7.028 Image Lab settings changed from the app
  bool recolour = (dragon_pal_pic != dragon_pic || dragon_pal_lab != dragon_lab_count); // 2.7 2.7.028 new picture or new settings
  if (dragon_fire) { recolour |= fire_step(palette, rps, dt, dragon_fire_fresh); dragon_fire_fresh = false; } // 2.7 2.7.027 colour the fire for this speed (2.7.028: true = palette rewritten)
  if (recolour)                                                                      // 2.7
  {                                                                                  // 2.7
    dragon_pal_pic = dragon_pic; dragon_pal_lab = dragon_lab_count;                  // 2.7
    if (dragon_tint && bpp <= 8) for (int i = 0; i < 256; i++) shown[i] = lab_dragon_colour(palette[i]); // 2.7 always from the picture's own colours
    dragon_pal = dragon_tint ? shown : palette;                                      // 2.7 neutral: exactly as before
  }                                                                                  // 2.7
  bool with_spokes = dragon_fire && fire_spin;                                       // 2.7 2.7.027 the fire turns with the staff: each spoke always reads the same line of it

  if (img == nullptr) {                                                          // 2.7 image could not be loaded: spokes off
#ifdef DRAGON_DEBUG                                                              // 2.7
    if (millis() - dragon_dbg_ms >= DRAGON_DEBUG_MS) { Serial.println("Dragon: no image in memory, spokes off"); dragon_dbg_ms = millis(); } // 2.7
#endif                                                                           // 2.7
    for (int s = 0; s < dragon_spokes; s++)                                      // 2.7
      for (int i = 0; i < dragon_leds; i++) dragon_spoke[s][i] = CRGB::Black;    // 2.7
    return;                                                                      // 2.7
  }                                                                              // 2.7

  // centre of the image, and image pixels per LED spacing                       // 2.7
  float cx = (width - 1) * 0.5f;                                                 // 2.7
  float cy = (dragon_h - 1) * 0.5f;                                              // 2.7 was height
  float half = (width < dragon_h ? width : dragon_h) * 0.5f;                     // 2.7 was height
  float scale = half / (dragon_hub_gap + (dragon_leds - 1) + DRAGON_LED_HALF);   // 2.7 image edge at the last LED's outer edge; was DRAGON_HUB_GAP + dragon_leds

  for (int s = 0; s < dragon_spokes; s++) {                                      // 2.7
    float a = (with_spokes ? 0 : dragon_angle) + s * (2.0f * PI / dragon_spokes) // 2.7 spoke angle 2.7.027 fire can turn with the spokes
              + DRAGON_IMAGE_ROTATION * PI / 180.0f;                             // 2.7 undo the app's turn
    float c = cosf(a), sn = sinf(a);                                             // 2.7
    for (int i = 0; i < dragon_leds; i++) {                                      // 2.7 LED 0 is at the hub end
      if (dragon_eo && (i & 1)) { dragon_spoke[s][i] = CRGB::Black; continue; }  // 2.7 2.7.028 Image Lab: every other LED off
      float r = (dragon_hub_gap + (dragon_flip ? dragon_leds - 1 - i : i)) * scale; // 2.7 2.7.028 flip: hub and tip swapped (was i)
      int x = (int)lroundf(cx + r * c);                                          // 2.7
      int y = (int)lroundf(cy + r * sn);                                         // 2.7
      dragon_spoke[s][i] = dragonPixel(img, x, y);                               // 2.7
    }                                                                            // 2.7
  }                                                                              // 2.7
#ifdef DRAGON_DEBUG                                                              // 2.7
  dragon_dbg_frames++;                                                           // 2.7
  dragon_dbg_draw_us += micros() - now;                                          // 2.7 time spent drawing this frame
  uint32_t ms = millis();                                                        // 2.7
  if (ms - dragon_dbg_ms >= DRAGON_DEBUG_MS) {                                   // 2.7
    float secs = (ms - dragon_dbg_ms) / 1000.0f;                                 // 2.7
    Serial.printf("Dragon: angle %5.1f deg, %.2f turns/s (%s), %.0f frames/s, image %dx%d %d-bit, scale %.2f\n", // 2.7
      dragon_angle * 180.0f / PI, rps, dragon_gyro_ok ? "gyro" : "slider", dragon_dbg_ms ? dragon_dbg_frames / secs : 0.0f, width, height, bpp, scale); // 2.7 was dragonRps()
    int mid = dragon_leds / 2, last = dragon_leds - 1;                           // 2.7
    for (int s = 0; s < dragon_spokes; s++) {                                    // 2.7 hub, middle and tip LED colours
      CRGB a = dragon_spoke[s][0], b = dragon_spoke[s][mid], c = dragon_spoke[s][last]; // 2.7
      Serial.printf("  spoke %d at %5.1f deg: LED0 %02X%02X%02X  LED%d %02X%02X%02X  LED%d %02X%02X%02X\n", // 2.7
        s + 1, fmodf(dragon_angle + s * (2.0f * PI / dragon_spokes), 2.0f * PI) * 180.0f / PI, // 2.7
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

// 2.7.010: copy a picture file's pixel rows into RAM so playback reads no flash.        // 2.7
// Reading from flash went through a 4 KB buffer: every 32 rows (of a 128-wide 8-bit       // 2.7
// picture) the next 4 KB had to be fetched, which took longer than a column and left a     // 2.7
// dark gap. No fixed size limit: uses what the heap can spare, keeping RAM_KEEP_FREE for  // 2.7
// Bluetooth and Wi-Fi. No room: plays from flash as before (flash_play is set).           // 2.7
#define RAM_KEEP_FREE 40960                                                       // 2.7
void Bitmap::ramFree()                                                           // 2.7
{                                                                                // 2.7
  if (ram_img != nullptr) { free(ram_img); ram_img = nullptr; }                  // 2.7
  in_ram = false; flash_play = false; ram_bytes = 0;                             // 2.7
}                                                                                // 2.7

void Bitmap::ramFill(File &source)                                               // 2.7
{                                                                                // 2.7
  ramFree();                                                                     // 2.7
  uint32_t need = (uint32_t)height * row_bytes;                                  // 2.7 all pixel rows
  size_t free_now = heap_caps_get_free_size(MALLOC_CAP_8BIT);                    // 2.7
  size_t largest = heap_caps_get_largest_free_block(MALLOC_CAP_8BIT);            // 2.7
  if (need > 0 && need <= largest && need + RAM_KEEP_FREE <= free_now)           // 2.7 room for it, and still enough left
    ram_img = (uint8_t *)malloc(need);                                           // 2.7
  if (ram_img != nullptr)                                                        // 2.7
  {                                                                              // 2.7
    source.seek(data_offs);                                                      // 2.7
    if (source.read(ram_img, need) == need) { in_ram = true; ram_bytes = need; } // 2.7
    else { free(ram_img); ram_img = nullptr; }                                   // 2.7 short read: play from flash
  }                                                                              // 2.7
  flash_play = !in_ram;                                                          // 2.7
  Serial.printf("Image: %s, %lu bytes of pixels (free %u, largest block %u)\n",  // 2.7
                in_ram ? "playing from RAM" : "playing from flash (no room in RAM)", // 2.7
                (unsigned long)need, (unsigned)free_now, (unsigned)largest);      // 2.7
}                                                                                // 2.7
