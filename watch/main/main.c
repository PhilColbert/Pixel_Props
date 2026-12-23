#include <stdio.h>
#include <string.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "driver/i2c.h"
#include "driver/gpio.h"
#include "esp_wifi.h"
#include "esp_event.h"
#include "esp_netif.h"
#include "esp_log.h"
#include "nvs_flash.h"

static const char *TAG = "twatch_diag";

#define I2C_PMU_PORT      I2C_NUM_0
#define I2C_PMU_SDA       21
#define I2C_PMU_SCL       22

#define AXP202_ADDR       0x34
#define PCF8563_ADDR      0x51
#define BMA423_ADDR       0x18

#define IR_TX_GPIO        13

static esp_err_t i2c_write_reg(uint8_t addr, uint8_t reg, uint8_t val) {
    uint8_t buf[2] = { reg, val };
    return i2c_master_write_to_device(I2C_PMU_PORT, addr, buf, sizeof(buf), pdMS_TO_TICKS(100));
}

static esp_err_t i2c_read_regs(uint8_t addr, uint8_t reg, uint8_t *data, size_t len) {
    return i2c_master_write_read_device(I2C_PMU_PORT, addr, &reg, 1, data, len, pdMS_TO_TICKS(100));
}

static void i2c_bus_init(void) {
    i2c_config_t cfg = {
        .mode = I2C_MODE_MASTER,
        .sda_io_num = I2C_PMU_SDA,
        .scl_io_num = I2C_PMU_SCL,
        .sda_pullup_en = GPIO_PULLUP_ENABLE,
        .scl_pullup_en = GPIO_PULLUP_ENABLE,
        .master.clk_speed = 400000,
    };
    ESP_ERROR_CHECK(i2c_param_config(I2C_PMU_PORT, &cfg));
    ESP_ERROR_CHECK(i2c_driver_install(I2C_PMU_PORT, cfg.mode, 0, 0, 0));
}

static void axp202_init_rails(void) {
    uint8_t reg28 = 0;
    if (i2c_read_regs(AXP202_ADDR, 0x28, &reg28, 1) == ESP_OK) {
        reg28 = (reg28 & 0x0F) | 0xF0;
        i2c_write_reg(AXP202_ADDR, 0x28, reg28);
    }
    uint8_t reg12 = 0;
    if (i2c_read_regs(AXP202_ADDR, 0x12, &reg12, 1) == ESP_OK) {
        reg12 |= (1 << 2);
        i2c_write_reg(AXP202_ADDR, 0x12, reg12);
    }
    uint8_t adc1 = 0;
    if (i2c_read_regs(AXP202_ADDR, 0x82, &adc1, 1) == ESP_OK) {
        i2c_write_reg(AXP202_ADDR, 0x82, adc1 | (1 << 7));
    }
}

static float axp202_batt_volts(void) {
    uint8_t v[2] = {0};
    if (i2c_read_regs(AXP202_ADDR, 0x78, v, 2) != ESP_OK) return -1.0f;
    uint16_t raw = ((uint16_t)v[0] << 4) | (v[1] & 0x0F);
    return raw * 1.1f / 1000.0f;
}

static void ir_pulse_test(void) {
    gpio_config_t io = {
        .pin_bit_mask = (1ULL << IR_TX_GPIO),
        .mode = GPIO_MODE_OUTPUT,
    };
    gpio_config(&io);
    for (int i = 0; i < 40; i++) {
        gpio_set_level(IR_TX_GPIO, 1);
        esp_rom_delay_us(13);
        gpio_set_level(IR_TX_GPIO, 0);
        esp_rom_delay_us(13);
    }
}

static int wifi_scan_count(void) {
    wifi_scan_config_t scan_cfg = { .show_hidden = true };
    if (esp_wifi_scan_start(&scan_cfg, true) != ESP_OK) return -1;
    uint16_t ap_num = 0;
    esp_wifi_scan_get_ap_num(&ap_num);
    return (int)ap_num;
}

void app_main(void) {
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ESP_ERROR_CHECK(nvs_flash_init());
    }

    i2c_bus_init();
    axp202_init_rails();
    ir_pulse_test();

    ESP_ERROR_CHECK(esp_netif_init());
    ESP_ERROR_CHECK(esp_event_loop_create_default());
    esp_netif_create_default_wifi_sta();
    wifi_init_config_t wcfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&wcfg));
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    ESP_ERROR_CHECK(esp_wifi_start());

    ESP_LOGI(TAG, "T-Watch 2020 ESP-IDF diag started");

    while (1) {
        uint8_t bma_id = 0;
        esp_err_t bma_ok = i2c_read_regs(BMA423_ADDR, 0x00, &bma_id, 1);

        uint8_t rtc_sec = 0;
        esp_err_t rtc_ok = i2c_read_regs(PCF8563_ADDR, 0x02, &rtc_sec, 1);

        float vbatt = axp202_batt_volts();
        int aps = wifi_scan_count();

        ESP_LOGI(TAG, "VBAT=%.2fV | BMA423_ID=0x%02X (%s) | RTC_SEC=0x%02X (%s) | APs=%d",
                 vbatt,
                 bma_id, (bma_ok == ESP_OK) ? "OK" : "ERR",
                 rtc_sec & 0x7F, (rtc_ok == ESP_OK) ? "OK" : "ERR",
                 aps);

        vTaskDelay(pdMS_TO_TICKS(5000));
    }
}