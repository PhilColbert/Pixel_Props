# One-time Wi-Fi updater for old Pixel Props (see README.md)
cmake_minimum_required(VERSION 3.22)
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
# The name below is checked by the updater, keep it as updateoldprop
project(updateoldprop)

# After every build, also save the updater as build/hoopfx.bin, the name it has on the server # // 2.7
# (only a copy of updateoldprop.bin; the updater itself is unchanged) # // 2.7
add_custom_command(TARGET app POST_BUILD # // 2.7
    COMMAND ${CMAKE_COMMAND} -E copy_if_different ${CMAKE_BINARY_DIR}/updateoldprop.bin ${CMAKE_BINARY_DIR}/hoopfx.bin # // 2.7
    COMMENT "Copying updateoldprop.bin to hoopfx.bin for the server") # // 2.7
