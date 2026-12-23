// Pins, addresses and start-up values are from LilyGO's TTGO_TWatch_Library (T-Watch 2020 V1 and V3).
#include "watch_hw.h"
#include "sdkconfig.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "driver/gpio.h"
#include "driver/i2c_master.h"
#include "driver/ledc.h"
#include "driver/spi_master.h"
#include "esp_heap_caps.h"
#include "esp_lcd_panel_io.h"
#include "esp_lcd_panel_ops.h"
#include "esp_lcd_panel_st7789.h"
#include "esp_log.h"

static const char *TAG = "watch_hw";

#define PIN_PMU_SDA    GPIO_NUM_21
#define PIN_PMU_SCL    GPIO_NUM_22
#define PIN_PMU_INT    GPIO_NUM_35
#define PIN_TOUCH_SDA  GPIO_NUM_23
#define PIN_TOUCH_SCL  GPIO_NUM_32
#define PIN_LCD_MOSI   GPIO_NUM_19
#define PIN_LCD_SCLK   GPIO_NUM_18
#define PIN_LCD_CS     GPIO_NUM_5
#define PIN_LCD_DC     GPIO_NUM_27
#define PIN_MOTOR      GPIO_NUM_4
#ifdef CONFIG_WATCH_V3
#define PIN_BACKLIGHT  GPIO_NUM_15
#define PIN_TOUCH_RST  GPIO_NUM_14
#else
#define PIN_BACKLIGHT  GPIO_NUM_12
#define TOUCH_FLIP_X                      // on P's V1, touch counts from right to left
#endif

#define AXP202_ADDR    0x35
#define FT6336_ADDR    0x38
#define SCREEN_LEVEL   160                // backlight, 0 to 255

static i2c_master_dev_handle_t pmu, touch;
static esp_lcd_panel_io_handle_t lcd_io;
static esp_lcd_panel_handle_t lcd;

// ---- I2C ----

static i2c_master_dev_handle_t i2c_device(i2c_port_num_t port, gpio_num_t sda, gpio_num_t scl, uint8_t addr)
{
  i2c_master_bus_config_t b = {};
  b.i2c_port = port;
  b.sda_io_num = sda;
  b.scl_io_num = scl;
  b.clk_source = I2C_CLK_SRC_DEFAULT;
  b.glitch_ignore_cnt = 7;
  b.flags.enable_internal_pullup = true;
  i2c_master_bus_handle_t bus;
  ESP_ERROR_CHECK(i2c_new_master_bus(&b, &bus));
  i2c_device_config_t d = {};
  d.dev_addr_length = I2C_ADDR_BIT_LEN_7;
  d.device_address = addr;
  d.scl_speed_hz = 100000;
  i2c_master_dev_handle_t dev;
  ESP_ERROR_CHECK(i2c_master_bus_add_device(bus, &d, &dev));
  return dev;
}
static bool reg_read(i2c_master_dev_handle_t dev, uint8_t reg, uint8_t *d, size_t n)
{
  return i2c_master_transmit_receive(dev, &reg, 1, d, n, 50) == ESP_OK;
}
static bool reg_write(i2c_master_dev_handle_t dev, uint8_t reg, uint8_t v)
{
  uint8_t b[2] = {reg, v};
  return i2c_master_transmit(dev, b, 2, 50) == ESP_OK;
}
static bool reg_change(i2c_master_dev_handle_t dev, uint8_t reg, uint8_t clear, uint8_t set)
{
  uint8_t v;
  return reg_read(dev, reg, &v, 1) && reg_write(dev, reg, (v & ~clear) | set);
}

// ---- AXP202 power chip ----

static void pmu_clear_events() { for (int r = 0x48; r <= 0x4C; r++) reg_write(pmu, r, 0xFF); }

static void pmu_begin()
{
  pmu = i2c_device(I2C_NUM_0, PIN_PMU_SDA, PIN_PMU_SCL, AXP202_ADDR);
  uint8_t id = 0;
  if (!reg_read(pmu, 0x03, &id, 1)) ESP_LOGE(TAG, "The power chip isn't answering: the screen will stay dark");
  else if (id != 0x41) ESP_LOGW(TAG, "Power chip ID is 0x%02X, expected 0x41 (AXP202)", id);
  reg_change(pmu, 0x36, 0x03, 0x00);      // side button held for 4 seconds: off
  reg_change(pmu, 0x32, 0x30, 0x08);      // charging light off
  reg_change(pmu, 0x33, 0x0F, 0x00);      // charge at 300 mA, the chip's lowest
  reg_change(pmu, 0x28, 0xF0, 0xF0);      // LDO2 at 3.3 V ...
  reg_change(pmu, 0x12, 0x01, 0x04);      // ... and on: it feeds the screen and backlight. EXTEN off
  reg_change(pmu, 0x82, 0x00, 0xCC);      // measure battery and USB, for the battery level
  for (int r = 0x40; r <= 0x44; r++) reg_write(pmu, r, r == 0x42 ? 0x02 : 0x00);   // only tell us about a short press
  pmu_clear_events();
  gpio_config_t g = {};
  g.pin_bit_mask = 1ULL << PIN_PMU_INT;
  g.mode = GPIO_MODE_INPUT;
  ESP_ERROR_CHECK(gpio_config(&g));
}
bool side_button_pressed()
{
  if (gpio_get_level(PIN_PMU_INT)) return false;
  uint8_t v = 0;
  bool pressed = reg_read(pmu, 0x4A, &v, 1) && (v & 0x02);
  pmu_clear_events();
  return pressed;
}
int battery_percent()
{
  uint8_t s, v;
  if (!reg_read(pmu, 0x01, &s, 1) || !(s & 0x20)) return -1;     // no battery found
  if (!reg_read(pmu, 0xB9, &v, 1) || (v & 0x80)) return -1;      // level not ready
  return v;
}
bool battery_charging()
{
  uint8_t s;
  return reg_read(pmu, 0x01, &s, 1) && (s & 0x40);
}

// ---- backlight and motor ----

static void pwm_begin(gpio_num_t pin, ledc_channel_t ch)
{
  ledc_channel_config_t c = {};
  c.gpio_num = pin;
  c.speed_mode = LEDC_LOW_SPEED_MODE;
  c.channel = ch;
  c.timer_sel = LEDC_TIMER_0;
  ESP_ERROR_CHECK(ledc_channel_config(&c));
}
static void pwm_set(ledc_channel_t ch, int duty)
{
  ledc_set_duty(LEDC_LOW_SPEED_MODE, ch, duty);
  ledc_update_duty(LEDC_LOW_SPEED_MODE, ch);
}
void motor_on(bool on) { pwm_set(LEDC_CHANNEL_1, on ? 128 : 0); }

// ---- ST7789 screen ----

static void lcd_begin(Canvas &c)
{
  for (auto &s : c.strip)
  {
    s = (uint16_t *)heap_caps_calloc(Canvas::SIZE * Canvas::STRIP_ROWS, 2, MALLOC_CAP_DMA | MALLOC_CAP_INTERNAL);
    ESP_ERROR_CHECK(s ? ESP_OK : ESP_ERR_NO_MEM);
  }
  spi_bus_config_t b = {};
  b.mosi_io_num = PIN_LCD_MOSI;
  b.miso_io_num = GPIO_NUM_NC;
  b.sclk_io_num = PIN_LCD_SCLK;
  b.quadwp_io_num = GPIO_NUM_NC;
  b.quadhd_io_num = GPIO_NUM_NC;
  b.max_transfer_sz = Canvas::SIZE * Canvas::STRIP_ROWS * 2;
  ESP_ERROR_CHECK(spi_bus_initialize(SPI2_HOST, &b, SPI_DMA_CH_AUTO));
  esp_lcd_panel_io_spi_config_t i = {};
  i.cs_gpio_num = PIN_LCD_CS;
  i.dc_gpio_num = PIN_LCD_DC;
  i.pclk_hz = 40000000;
  i.trans_queue_depth = Canvas::STRIPS;
  i.lcd_cmd_bits = 8;
  i.lcd_param_bits = 8;
  ESP_ERROR_CHECK(esp_lcd_new_panel_io_spi(SPI2_HOST, &i, &lcd_io));
  esp_lcd_panel_dev_config_t p = {};
  p.rgb_ele_order = LCD_RGB_ELEMENT_ORDER_RGB;
  p.bits_per_pixel = 16;
  p.reset_gpio_num = GPIO_NUM_NC;
  ESP_ERROR_CHECK(esp_lcd_new_panel_st7789(lcd_io, &p, &lcd));
  ESP_ERROR_CHECK(esp_lcd_panel_reset(lcd));
  vTaskDelay(pdMS_TO_TICKS(120));
  ESP_ERROR_CHECK(esp_lcd_panel_init(lcd));

  static const struct { uint8_t cmd, n, d[14]; } tune[] = {      // voltages and colour curves for this screen
    {0xB6, 2, {0x0A, 0x82}}, {0xB2, 5, {0x0C, 0x0C, 0x00, 0x33, 0x33}}, {0xB7, 1, {0x35}}, {0xBB, 1, {0x28}},
    {0xC0, 1, {0x0C}}, {0xC2, 2, {0x01, 0xFF}}, {0xC3, 1, {0x10}}, {0xC4, 1, {0x20}}, {0xC6, 1, {0x0F}}, {0xD0, 2, {0xA4, 0xA1}},
    {0xE0, 14, {0xD0, 0x00, 0x02, 0x07, 0x0A, 0x28, 0x32, 0x44, 0x42, 0x06, 0x0E, 0x12, 0x14, 0x17}},
    {0xE1, 14, {0xD0, 0x00, 0x02, 0x07, 0x0A, 0x28, 0x31, 0x54, 0x47, 0x0E, 0x1C, 0x17, 0x1B, 0x1E}} };
  for (auto &t : tune) ESP_ERROR_CHECK(esp_lcd_panel_io_tx_param(lcd_io, t.cmd, t.d, t.n));

  ESP_ERROR_CHECK(esp_lcd_panel_invert_color(lcd, true));
  ESP_ERROR_CHECK(esp_lcd_panel_mirror(lcd, true, true));        // the screen is mounted upside down in the watch
  ESP_ERROR_CHECK(esp_lcd_panel_set_gap(lcd, 0, 80));
  c.fillScreen(0);
  lcd_flush(c);
  ESP_ERROR_CHECK(esp_lcd_panel_disp_on_off(lcd, true));
}
void lcd_flush(Canvas &c)
{
  if (c.dirty_top >= c.dirty_end) return;
  for (int i = 0; i < Canvas::STRIPS; i++)
  {
    int first = i * Canvas::STRIP_ROWS, a = c.dirty_top - first, b = c.dirty_end - first;
    if (a < 0) a = 0;
    if (b > Canvas::STRIP_ROWS) b = Canvas::STRIP_ROWS;
    if (a < b) esp_lcd_panel_draw_bitmap(lcd, 0, first + a, Canvas::SIZE, first + b, c.strip[i] + a * Canvas::SIZE);
  }
  esp_lcd_panel_io_tx_param(lcd_io, 0x00, nullptr, 0);           // NOP: waits until the rows have really gone
  c.dirty_top = Canvas::SIZE; c.dirty_end = 0;
}
void lcd_power(bool on)
{
  if (on)
  {
    esp_lcd_panel_disp_sleep(lcd, false);
    vTaskDelay(pdMS_TO_TICKS(120));
    pwm_set(LEDC_CHANNEL_0, SCREEN_LEVEL);
  }
  else
  {
    pwm_set(LEDC_CHANNEL_0, 0);
    esp_lcd_panel_disp_sleep(lcd, true);
  }
}

// ---- FT6336 touch ----

static void touch_begin()
{
#ifdef PIN_TOUCH_RST
  gpio_reset_pin(PIN_TOUCH_RST);
  gpio_set_direction(PIN_TOUCH_RST, GPIO_MODE_OUTPUT);
  gpio_set_level(PIN_TOUCH_RST, 0);
  vTaskDelay(pdMS_TO_TICKS(8));
  gpio_set_level(PIN_TOUCH_RST, 1);
  vTaskDelay(pdMS_TO_TICKS(100));
#endif
  touch = i2c_device(I2C_NUM_1, PIN_TOUCH_SDA, PIN_TOUCH_SCL, FT6336_ADDR);
  uint8_t v;
  if (!reg_read(touch, 0x02, &v, 1)) ESP_LOGE(TAG, "The touch chip isn't answering");
}
bool touch_read(int &x, int &y)
{
  uint8_t b[5];                                                  // number of fingers, then x and y
  if (!reg_read(touch, 0x02, b, 5) || b[0] == 0 || b[0] > 2) return false;
  x = (b[1] & 0x0F) << 8 | b[2];
  y = (b[3] & 0x0F) << 8 | b[4];
#ifdef TOUCH_FLIP_X
  x = Canvas::SIZE - 1 - x;
#endif
  return true;
}

extern Canvas screen;
void hw_begin()
{
  pmu_begin();
  ledc_timer_config_t t = {};
  t.speed_mode = LEDC_LOW_SPEED_MODE;
  t.duty_resolution = LEDC_TIMER_8_BIT;
  t.timer_num = LEDC_TIMER_0;
  t.freq_hz = 1000;
  t.clk_cfg = LEDC_AUTO_CLK;
  ESP_ERROR_CHECK(ledc_timer_config(&t));
  pwm_begin(PIN_BACKLIGHT, LEDC_CHANNEL_0);
  pwm_begin(PIN_MOTOR, LEDC_CHANNEL_1);
  lcd_begin(screen);
  touch_begin();
  pwm_set(LEDC_CHANNEL_0, SCREEN_LEVEL);
}
