idf_component_register(SRCS "updateoldprop.c" "table.c" "httpget.c"
                       INCLUDE_DIRS "."
                       PRIV_REQUIRES app_update bootloader_support esp_app_format spi_flash
                                     esp_partition esp_wifi esp_netif esp_event nvs_flash
                                     lwip esp_rom esp_driver_gpio log)
