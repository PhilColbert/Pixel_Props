/*

  Bitmap.h - Support for Bitmap Images

  Based on code from Freetronics FTOLED Library:
  https://github.com/freetronics/FTOLED

*/

#ifndef BITMAP_H_
#define BITMAP_H_

#include "hidef.h"

#include <FastLED.h>
//#include "progmem_compat.h"



#ifndef __SD_H__
//class File; /* Provided by SD library except sometimes on Yun, see comment at top of FTOLED_BMP.cpp */
#endif
#include <Arduino.h>
#include <FS.h>

//extern unsigned char pattern_to_save[30000];

// Status code returned by displayBMP()

enum BMP_Status {
  BMP_OK = 0,                          // Image Displayed OK
  BMP_INVALID_FORMAT = 1,              // Not a BMP file
  BMP_UNSUPPORTED_HEADER = 2,          // Has a rare BMP header format (not v2 or v3)
  BMP_TOO_MANY_COLOURS = 3,            // Is a 32bpp image (not supported)
  BMP_COMPRESSION_NOT_SUPPORTED = 4,   // Uses RLE or another unsupported compression format
  BMP_UNSUPPORTED_COLOURS = 5,         // Uses non-standard colour format
  BMP_ORIGIN_OUTSIDE_IMAGE = 6         // You've asked to crop a section that doesn't exist in the image
};


struct OLED_Colour
{
  uint8_t red   : 5;
  uint8_t green : 6;
  uint8_t blue  : 5;
};

// Dragon staff (prop type 'd') full-circle image settings                      // 2.7
#define DRAGON_HUB_GAP   3.04f  // distance from staff centre to LED 0, in LED spacings: 21.11 mm / 6.944 mm (30 LEDs, centres 21.11 to 222.50 mm) // 2.7 was 5.76 (40 mm), before that 7.2
#define DRAGON_LED_HALF  0.36f  // half an LED's width in LED spacings: 2.5 mm / 6.944 mm. Image edge = outer edge of the last LED (225.00 mm) // 2.7
#define DRAGON_SPOKES    3      // spokes, evenly spaced (120 degrees apart)    // 2.7
#define DRAGON_MIN_RPS   0.25f  // turns per second at the slowest speed (y)   // 2.7
#define DRAGON_MAX_RPS   4.0f   // turns per second at the fastest speed (y)   // 2.7
#define DRAGON_MAX_FILE  30000  // largest uploaded image copied into memory    // 2.7
#define DRAGON_ANIM_PIECE 512   // animation: bytes of the next frame read per redraw // 2.7
#define DRAGON_ANIM_MS_DEFAULT 100 // animation: frame time if the file gives none // 2.7
// 2.7 Spin rate from the gyro (MPU-9250). The board lies flat in the plane the spokes
// 2.7 turn in (x along the spin, y along the spoke), so the spin is about the gyro's z.
#define DRAGON_GYRO_AXIS 2       // 2.7 gyro axis the staff spins about: 0 x, 1 y, 2 z
#define DRAGON_GYRO_SIGN 1.0f    // 2.7 change to -1.0f if the image smears (turns twice as fast) instead of standing still
#define DRAGON_GYRO_MS 5         // 2.7 read the gyro every 5 ms (200 times a second)
// 2.7 Rest mode: when the staff hasn't moved at all (no turning on any gyro axis and no change
// 2.7 in the accelerometer) for DRAGON_REST_MS, the spokes play the start-up rainbow run in place
// 2.7 of the sequence. Any movement goes straight back to the sequence (which kept running unseen).
#define DRAGON_REST_MS        5000  // 2.7 still for this long = at rest (was 2000)
#define DRAGON_REST_READ_MS   20    // 2.7 read the motion sensor every 20 ms for the rest check
#define DRAGON_REST_GYRO_DPS  30.0f // 2.7 turning faster than this on any axis (deg/s) = moving
#define DRAGON_REST_ACCEL_G   0.15f // 2.7 any accelerometer axis changing by more than this (g) = moving
extern volatile float dragon_gyro_rps; // 2.7 spin rate from the gyro, turns/s, + or - by direction (set in main.cpp)
extern volatile bool dragon_gyro_ok;   // 2.7 true while the gyro is giving readings; otherwise the speed slider is used
#define DRAGON_FRAME_US  100    // pause between frames in place of pattern_delay // 2.7
#define DRAGON_IMAGE_ROTATION 90.0f // degrees; the app turns images 90 deg anticlockwise on upload, this turns them back // 2.7
#define DRAGON_DEBUG             // serial messages while testing; comment out to turn off // 2.7
#define DRAGON_DEBUG_MS  500    // how often the spoke message prints             // 2.7
#define DRAGON_DIAG              // once per pattern: why an image shows, is black, or is missing; comment out to turn off // 2.7
#define PATTERN_DIAG             // checks every pattern file at start-up and each upload; comment out to turn off // 2.7

class Bitmap {

public:
  void setDragon(CRGB *spoke1, CRGB *spoke2, CRGB *spoke3, int leds_per_spoke); // 2.7
  bool dragon = false;          // 2.7 true only when prop type is 'd'

  BMP_Status load(const uint8_t *pgm_addr);
  void next();
  void nextFree();
  void displayRow(const uint8_t *pgm_addr, uint32_t tick); // 2.7 was uint8_t tick (tick change, 2.7.009: pictures of any length)

  BMP_Status load(File &source);
  void displayRow(File &source, uint32_t tick); // 2.7 was uint8_t tick

  uint16_t getWidth() { return width; };
  uint16_t getHeight() { return height; };
  uint16_t getDepth() { return bpp; };
  bool just_loaded = false;     // 2.7 set when a picture has just been read; main.cpp reports its size once and clears it
  void ramFree();               // 2.7 drop the RAM copy of the picture (2.7.010); also before a Wi-Fi update
  bool in_ram = false;          // 2.7 true while a picture file plays from its RAM copy
  bool flash_play = false;      // 2.7 true when a picture file had to play from flash (no room in RAM)
  uint32_t ram_bytes = 0;       // 2.7 size of the RAM copy


protected:
  uint16_t width, height, bpp, compression;
  uint32_t data_offs;
  uint16_t row_bits, row_bytes;
  //OLED_Colour*palette;
  CRGB palette[256]; // 2.7 was [3000]: a colour table never has more than 256 entries (1, 4 or 8-bit); saves 8,232 bytes of RAM
  bool rgb565;


  bool loaded = false;
  //uint8_t *f;
   
  

  template<typename SourceType> BMP_Status _load(SourceType &source);
  template<typename SourceType> void _displayRow(SourceType &source, uint32_t tick); // 2.7 was uint8_t tick

  CRGB *dragon_spoke[DRAGON_SPOKES] = {nullptr};  // 2.7 LED buffer for each spoke
  int dragon_leds = 0;                            // 2.7 LEDs on each spoke
  uint8_t *dragon_img = nullptr;                  // 2.7 RAM copy of an uploaded image
  uint8_t *ram_img = nullptr;                     // 2.7 RAM copy of a picture file's pixel rows (2.7.010): no flash reads while it plays
  void ramFill(File &source);                     // 2.7
  float dragon_angle = 0;                         // 2.7 current spoke 1 angle, radians
  uint32_t dragon_last_us = 0;                    // 2.7 time of the last frame
  uint32_t dragon_dbg_ms = 0;                     // 2.7 last debug message time
  uint32_t dragon_dbg_frames = 0;                 // 2.7 frames since last debug message
  uint32_t dragon_dbg_draw_us = 0;                // 2.7 total drawing time since last message
  uint32_t dragon_dbg_other_us = 0;               // 2.7 total time between draws (show + loop)
  uint32_t dragon_dbg_end_us = 0;                 // 2.7 when the last draw finished
  bool dragon_dbg_builtin_said = false;           // 2.7 built-in image message printed once per pattern
  bool dragon_diag_said = false;                  // 2.7 diagnostics printed once per pattern
  void dragonDiag(File &source, BMP_Status st);   // 2.7 prints why an uploaded image shows or not
  void dragonFree();                              // 2.7
  void dragonLoadFile(File &source);              // 2.7
  void dragonDraw(const uint8_t *img);            // 2.7
  CRGB dragonPixel(const uint8_t *img, int x, int y); // 2.7
  uint32_t dragon_pix_offs = 0;                   // 2.7 where pixels start in the buffer drawn (data_offs, or 0 for an animation frame)
  uint16_t dragon_h = 0;                          // 2.7 height drawn (height, or one frame for an animation)
  // 2.7 Animation: a 64 x (64 x N) image with N in the file header (bytes 8-9) and the
  // 2.7 frame time in ms (bytes 6-7). Frame k = file rows 64k..64k+63. Two frame buffers:
  // 2.7 one is drawn while the next is read in pieces between redraws, then they swap.
  bool dragon_anim = false;                       // 2.7
  uint16_t dragon_anim_frames = 0;                // 2.7 N
  uint16_t dragon_anim_ms = 0;                    // 2.7 time each frame is shown
  uint32_t dragon_anim_frame_bytes = 0;           // 2.7 bytes in one frame
  uint8_t *dragon_anim_buf[2] = {nullptr, nullptr}; // 2.7 [0] shown, [1] being loaded
  uint16_t dragon_anim_next = 0;                  // 2.7 frame being loaded into [1]
  uint32_t dragon_anim_got = 0;                   // 2.7 bytes of it loaded so far
  uint32_t dragon_anim_due_ms = 0;                // 2.7 when to show it
  bool dragonAnimStart(File &source);             // 2.7 true if the file is an animation (frame 0 loaded)
  void dragonAnimStep(File &source);              // 2.7 reads a piece of the next frame, swaps when due
};

#endif
