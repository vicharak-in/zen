cmake_minimum_required(VERSION 3.20)

set(PICO_BOARD zen_rp2350b CACHE STRING "Pico SDK board identifier")
list(APPEND PICO_BOARD_HEADER_DIRS "${CMAKE_CURRENT_LIST_DIR}/boards")
if(NOT PICO_SDK_PATH)
    set(PICO_SDK_PATH "$ENV{PICO_SDK_PATH}")
endif()
if(NOT EXISTS "${PICO_SDK_PATH}/external/pico_sdk_import.cmake")
    message(FATAL_ERROR "Set PICO_SDK_PATH to a Pico SDK checkout (2.2.0 or newer).")
endif()
include("${PICO_SDK_PATH}/external/pico_sdk_import.cmake")
project(zen_fpga_demo LANGUAGES C CXX ASM)
pico_sdk_init()
find_package(Python3 REQUIRED COMPONENTS Interpreter)

set(ZEN_BOARD r4 CACHE STRING "FPGA board: r4 or r8")
set(ZEN_DEMO blink CACHE STRING "FPGA demo: blink, pwm or alu")
set(ZEN_BITSTREAM "" CACHE FILEPATH "Optional absolute path to an FPGA .bin image")
set(ZEN_ROOT "${CMAKE_CURRENT_LIST_DIR}/../../..")
if(ZEN_BITSTREAM)
    set(image "${ZEN_BITSTREAM}")
elseif(ZEN_DEMO STREQUAL "blink")
    string(TOUPPER "${ZEN_BOARD}" board_upper)
    set(image "${ZEN_ROOT}/examples/led-btn/bitstream/led-btn-${board_upper}.bin")
elseif(ZEN_DEMO MATCHES "^(pwm|alu)$" AND ZEN_BOARD STREQUAL "r4")
    set(image "${ZEN_ROOT}/examples/zink-${ZEN_DEMO}/bitstream/zink-${ZEN_DEMO}.hex.bin")
else()
    message(FATAL_ERROR "Choose blink for R4/R8 or pwm/alu for R4, or provide ZEN_BITSTREAM.")
endif()

set(header "${CMAKE_CURRENT_BINARY_DIR}/zen_image.h")
add_custom_command(OUTPUT "${header}"
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/prepare-demo.py"
            --board "${ZEN_BOARD}" --demo "${ZEN_DEMO}" --bitstream "${image}" --header "${header}"
    DEPENDS prepare-demo.py "${image}"
    VERBATIM)

add_executable(zen_fpga_demo main.c zen_demo.c "${ZEN_ROOT}/zink/mcu/bus.c" "${header}")
target_include_directories(zen_fpga_demo PRIVATE "${CMAKE_CURRENT_BINARY_DIR}" "${ZEN_ROOT}/zink/mcu")
target_link_libraries(zen_fpga_demo PRIVATE pico_stdlib hardware_gpio)
pico_enable_stdio_uart(zen_fpga_demo 0)
pico_enable_stdio_usb(zen_fpga_demo 1)
pico_add_extra_outputs(zen_fpga_demo)
