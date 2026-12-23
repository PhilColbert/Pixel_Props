#include "bands.h"
#include <math.h>

static const float PI_F = 3.14159265f;
static float wave_cos[FFT_SIZE / 2], wave_sin[FFT_SIZE / 2], fade[FFT_SIZE];
static float re[FFT_SIZE], im[FFT_SIZE];
static int first_bin[BANDS + 1];               // band i is made of bins first_bin[i] up to first_bin[i + 1] - 1
static float top_db = TOP_LOWEST_DB;

float band_edge(int i) { return BAND_LOW_HZ * powf(BAND_HIGH_HZ / BAND_LOW_HZ, (float)i / BANDS); }

void bands_begin()
{
  for (int i = 0; i < FFT_SIZE / 2; i++)
  {
    wave_cos[i] = cosf(2 * PI_F * i / FFT_SIZE);
    wave_sin[i] = -sinf(2 * PI_F * i / FFT_SIZE);
  }
  for (int i = 0; i < FFT_SIZE; i++) fade[i] = 0.5f - 0.5f * cosf(2 * PI_F * i / FFT_SIZE);   // Hann window
  for (int i = 0; i <= BANDS; i++) first_bin[i] = (int)ceilf(band_edge(i) * FFT_SIZE / SAMPLE_RATE);
  top_db = TOP_LOWEST_DB;
}

// Fast Fourier transform of re[] and im[], in place
static void fft()
{
  for (int i = 1, j = 0; i < FFT_SIZE; i++)
  {
    int bit = FFT_SIZE >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j)
    {
      float t = re[i]; re[i] = re[j]; re[j] = t;
      t = im[i]; im[i] = im[j]; im[j] = t;
    }
  }
  for (int len = 2; len <= FFT_SIZE; len <<= 1)
  {
    int half = len / 2, step = FFT_SIZE / len;
    for (int s = 0; s < FFT_SIZE; s += len)
      for (int k = 0; k < half; k++)
      {
        float c = wave_cos[k * step], n = wave_sin[k * step];
        int a = s + k, b = a + half;
        float x = re[b] * c - im[b] * n, y = re[b] * n + im[b] * c;
        re[b] = re[a] - x; im[b] = im[a] - y;
        re[a] += x; im[a] += y;
      }
  }
}

void bands_measure(const float *samples, float db[BANDS])
{
  float mean = 0;
  for (int i = 0; i < FFT_SIZE; i++) mean += samples[i];
  mean /= FFT_SIZE;                            // the microphone's zero isn't exactly 0
  for (int i = 0; i < FFT_SIZE; i++) { re[i] = (samples[i] - mean) * fade[i]; im[i] = 0; }
  fft();
  const float full = 3.0f * FFT_SIZE * FFT_SIZE / 32.0f;   // what a full-size tone adds up to with this window
  for (int b = 0; b < BANDS; b++)
  {
    float power = 0;
    for (int k = first_bin[b]; k < first_bin[b + 1]; k++) power += re[k] * re[k] + im[k] * im[k];
    db[b] = 10 * log10f(power / full + 1e-12f);
  }
}

void bands_bars(const float db[BANDS], float bar[BANDS])
{
  top_db -= TOP_FALL_DB * FFT_STEP / SAMPLE_RATE;
  if (top_db < TOP_LOWEST_DB) top_db = TOP_LOWEST_DB;
  for (int b = 0; b < BANDS; b++) if (db[b] > top_db) top_db = db[b];
  for (int b = 0; b < BANDS; b++)
  {
    float v = 1 + (db[b] - top_db) / BAR_RANGE_DB;
    bar[b] = v < 0 ? 0 : v;
  }
}
