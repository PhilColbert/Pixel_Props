// Converted Bitmap Images:
// 2.7.007: only fabricbl and the no-pattern logo stay built in (saves ~82 KB of flash).    // 2.7
// The other 19 pictures (spiral, mooncake, SM_sine, a62, burst_blue_sun, flake1,            // 2.7
// sacred_honeycomb_teal, zbears2, chaser_sparkle, science_rbw_waveform, greek_rainbow_01,  // 2.7
// element_flames_blue_2, flower_of_life_rainbow_1, arrow_blue_green, burst_flower_rbw,     // 2.7
// cretan_meander_rbw, element_lightning_sunset, snowfall, stars_grad_sunset_sparkle)       // 2.7
// are uploaded by the app as files instead. A sequence entry "!NNname" for one of them      // 2.7
// now plays the file "/name" if it is on the prop, otherwise the no-pattern logo.           // 2.7
// Their .h files are left in images/ but no longer included.                                // 2.7

#include "images/fabricbl.h" //0
#include "images/nopattern.h" //1   // 2.7 was 20


const uint8_t* PROGMEM images[] {

  fabricbl,
  nopattern   // 2.7 was 20th, after the 19 removed pictures


};

#define NUM_IMAGES (sizeof(images) / sizeof(images[0]))
#define BUILTIN_PICTURES 1   // 2.7 built-in pictures a sequence can name (!00 only); the no-pattern logo is not one of them
