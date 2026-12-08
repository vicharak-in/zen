#ifndef ZEN_RP2350B_H
#define ZEN_RP2350B_H

pico_board_cmake_set(PICO_PLATFORM, rp2350)
#define PICO_RP2350A 0

// Minimal USB-only demo target; link against only the first 2 MiB of flash.
// No Pico board's UART, LED, SPI, or other default pin assignments are inherited.
pico_board_cmake_set_default(PICO_FLASH_SIZE_BYTES, (2 * 1024 * 1024))
#ifndef PICO_FLASH_SIZE_BYTES
#define PICO_FLASH_SIZE_BYTES (2 * 1024 * 1024)
#endif
pico_board_cmake_set_default(PICO_RP2350_A2_SUPPORTED, 1)
#ifndef PICO_RP2350_A2_SUPPORTED
#define PICO_RP2350_A2_SUPPORTED 1
#endif

#endif
