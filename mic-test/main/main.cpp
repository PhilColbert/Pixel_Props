// Microphone test for the Pixel Props sound equaliser: INMP441 on an ESP32.
//
// Listens, splits the sound into 16 frequency bands and prints them over USB, 10 lines a second.
// It has no LED, Bluetooth or Wi-Fi code. Use it on a spare ESP32 board: flashing it replaces what is on there.
//
// main.cpp   the microphone and the printing        bands.cpp   sound samples to 16 bands
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "driver/gpio.h"
#include "driver/i2s_std.h"
#include "esp_err.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "bands.h"

#define MIC_SCK  GPIO_NUM_26
#define MIC_WS   GPIO_NUM_33
#define MIC_SD   GPIO_NUM_32
// Microphone VDD to 3.3 V, GND and L/R to GND

#define PRINT_MS       100
#define HEADING_LINES  20                      // the frequencies are printed again after this many lines
#define SPL_AT_FULL    120.0f                  // INMP441: its loudest signal is 120 dB of real sound

static i2s_chan_handle_t mic;
static int32_t raw[FFT_STEP * 2];              // left and right in turn; the microphone fills only one of them
static float sound[FFT_SIZE];

static void mic_begin()
{
  i2s_chan_config_t chan = I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_0, I2S_ROLE_MASTER);
  chan.dma_desc_num = 8;                       // holds 93 ms, so printing can't make it miss sound
  chan.dma_frame_num = 256;
  ESP_ERROR_CHECK(i2s_new_channel(&chan, nullptr, &mic));
  i2s_std_config_t cfg = {};
  cfg.clk_cfg = I2S_STD_CLK_DEFAULT_CONFIG(SAMPLE_RATE);
  cfg.slot_cfg = I2S_STD_PHILIPS_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_32BIT, I2S_SLOT_MODE_STEREO);
  cfg.gpio_cfg.mclk = I2S_GPIO_UNUSED;
  cfg.gpio_cfg.bclk = MIC_SCK;
  cfg.gpio_cfg.ws = MIC_WS;
  cfg.gpio_cfg.dout = I2S_GPIO_UNUSED;
  cfg.gpio_cfg.din = MIC_SD;
  ESP_ERROR_CHECK(i2s_channel_init_std_mode(mic, &cfg));
  ESP_ERROR_CHECK(gpio_set_pull_mode(MIC_SD, GPIO_PULLDOWN_ONLY));   // the side the microphone doesn't use reads 0
  ESP_ERROR_CHECK(i2s_channel_enable(mic));
}

static void mic_read()
{
  size_t got = 0;
  ESP_ERROR_CHECK(i2s_channel_read(mic, raw, sizeof(raw), &got, 1000));
}

// How many different-from-the-last samples one side has: a working microphone always has some noise
static int changes(int side)
{
  int n = 0;
  for (int i = 1; i < FFT_STEP; i++) if ((raw[2 * i + side] >> 8) != (raw[2 * i - 2 + side] >> 8)) n++;
  return n;
}

// Waits until the microphone is sending. Returns the side it is on: 0 or 1.
static int find_mic()
{
  for (;;)
  {
    for (int i = 0; i < 20; i++) mic_read();   // about half a second, also lets the microphone start up
    int a = changes(0), b = changes(1);
    if (a > FFT_STEP / 4 || b > FFT_STEP / 4)
    {
      printf("Microphone found.\n");
      return a >= b ? 0 : 1;
    }
    int32_t v = raw[0] >> 8;
    if (v == 0 && (raw[1] >> 8) == 0) printf("No microphone: only zeros. Check VDD, GND, and the SD wire on GPIO %d.\n", MIC_SD);
    else printf("No microphone: stuck at %ld. Check the SCK wire on GPIO %d and WS on GPIO %d, and for shorts.\n", (long)v, MIC_SCK, MIC_WS);
  }
}

static void heading()
{
  printf("\n  Hz");
  for (int b = 0; b < BANDS; b++)
  {
    float hz = sqrtf(band_edge(b) * band_edge(b + 1));       // the middle of the band
    if (hz < 1000) printf("%5.0f", hz); else printf("%4.1fk", hz / 1000);
  }
  printf("   loudness\n");
}

extern "C" void app_main()
{
  printf("\nPixel Props microphone test. SCK %d, WS %d, SD %d\n", MIC_SCK, MIC_WS, MIC_SD);
  bands_begin();
  mic_begin();
  int side = find_mic();
  printf("Each number is one bar, 0 (empty) to 9 (full). It adjusts to quiet and loud music by itself.\n");

  float db[BANDS], bar[BANDS], shown[BANDS] = {}, loudest = 0;
  int64_t print_at = 0, slowest_us = 0;
  int lines = 0, quiet = 0;
  for (;;)
  {
    mic_read();
    quiet = changes(side) == 0 ? quiet + 1 : 0;
    if (quiet > 40)                            // about a second with nothing at all
    {
      printf("The microphone stopped.\n");
      side = find_mic();
      quiet = 0; lines = 0;
    }
    memmove(sound, sound + FFT_STEP, (FFT_SIZE - FFT_STEP) * sizeof(float));
    for (int i = 0; i < FFT_STEP; i++)
    {
      float v = (raw[2 * i + side] >> 8) / 8388608.0f;       // 24 bits to -1 to 1
      sound[FFT_SIZE - FFT_STEP + i] = v;
      if (fabsf(v) > loudest) loudest = fabsf(v);
    }
    int64_t start = esp_timer_get_time();
    bands_measure(sound, db);
    bands_bars(db, bar);
    int64_t took = esp_timer_get_time() - start;
    if (took > slowest_us) slowest_us = took;
    for (int b = 0; b < BANDS; b++) if (bar[b] > shown[b]) shown[b] = bar[b];   // the highest since the last line

    if (esp_timer_get_time() < print_at) continue;
    print_at = esp_timer_get_time() + PRINT_MS * 1000;
    if (lines++ % HEADING_LINES == 0)
    {
      if (lines > 1) printf("(working out the bands took up to %.1f ms of every %.1f)\n", slowest_us / 1000.0f, 1000.0f * FFT_STEP / SAMPLE_RATE);
      heading();
    }
    float power = 0;
    for (int b = 0; b < BANDS; b++) power += powf(10, db[b] / 10);
    printf("    ");
    for (int b = 0; b < BANDS; b++) printf("%5d", (int)(shown[b] * 9 + 0.5f));
    printf("   %3.0f dB%s\n", SPL_AT_FULL + 10 * log10f(power), loudest > 0.98f ? "  TOO LOUD" : "");
    memset(shown, 0, sizeof(shown));
    loudest = 0;
  }
}
