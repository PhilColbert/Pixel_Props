cmake_minimum_required(VERSION 3.22)
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
project(pixel_props)

# Do not stop the build on warnings inside the Arduino component
idf_component_get_property(arduino_lib espressif__arduino-esp32 COMPONENT_LIB)
target_compile_options(${arduino_lib} PRIVATE -Wno-error -w)   # 2.7 -w: hide warnings inside the Arduino library (not our code)

# Same for FastLED
idf_component_get_property(fastled_lib FastLED COMPONENT_LIB)
target_compile_options(${fastled_lib} PRIVATE -Wno-error -w)   # 2.7 -w: hide warnings inside FastLED (not our code)
