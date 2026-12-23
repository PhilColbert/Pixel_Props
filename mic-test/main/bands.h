// Turns sound samples into 16 frequency bands. Nothing in here depends on the ESP32.
#pragma once

#define SAMPLE_RATE   22050                    // samples a second
#define FFT_SIZE      1024                     // samples looked at each time, 46 ms
#define FFT_STEP      512                      // new samples each time, so about 43 results a second
#define BANDS         16
#define BAND_LOW_HZ   60.0f                    // bottom of the first band
#define BAND_HIGH_HZ  10000.0f                 // top of the last band

#define BAR_RANGE_DB  30.0f                    // a bar goes from empty to full over this much loudness
#define TOP_FALL_DB   3.0f                     // after a loud part, the automatic level comes down this much a second
#define TOP_LOWEST_DB -60.0f                   // it never goes below this, so a quiet room stays mostly empty

void bands_begin();
float band_edge(int i);                        // Hz: the bottom of band i, or the top of band i - 1
// In: FFT_SIZE samples, -1 to 1. Out: loudness of each band in dB, 0 = the loudest tone the microphone can send.
void bands_measure(const float *samples, float db[BANDS]);
// The automatic level: turns loudness into bars from 0 (empty) to 1 (full). Call once per measurement.
void bands_bars(const float db[BANDS], float bar[BANDS]);
