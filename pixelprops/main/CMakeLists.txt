idf_component_register(
    SRCS
        "main.cpp"
        "Bitmap.cpp"
        "WiFiHelper.cpp"
        "pixel_props_ota.cpp"
        "file_commands.cpp"
        "9DOF/Adafruit_9DOF.cpp"
        "L3GD20/Adafruit_L3GD20_U.cpp"
        "LSM303DLHC/Adafruit_LSM303_U.cpp"
        "Sensor/Adafruit_Sensor.cpp"
        "MPU9250/src/MPU9250_asukiaaa.cpp"
    INCLUDE_DIRS
        "." "ArduinoJson/src" "9DOF" "L3GD20" "LSM303DLHC" "Sensor" "MPU9250/src"
    PRIV_REQUIRES
        espressif__arduino-esp32 FastLED bt app_update esp_partition nvs_flash esp_wifi lwip esp_system esp_hal_wdt esp_timer
)

# Old code: report these as warnings instead of stopping the build
target_compile_options(${COMPONENT_LIB} PRIVATE -Wno-error -Wno-format)
target_compile_options(${COMPONENT_LIB} PRIVATE $<$<COMPILE_LANGUAGE:CXX>:-fpermissive>)
