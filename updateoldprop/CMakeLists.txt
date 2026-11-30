# One-time Wi-Fi updater for old Pixel Props (see README.md)
cmake_minimum_required(VERSION 3.22)
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
# The name below is checked by the updater, keep it as updateoldprop
project(updateoldprop)
