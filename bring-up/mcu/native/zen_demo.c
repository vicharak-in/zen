#include <stdio.h>

#include "hardware/gpio.h"
#include "pico/time.h"

#include "bus.h"
#include "zen_demo.h"
#include "zen_image.h"

#if !PICO_RP2350 || PICO_RP2350A || !defined(__arm__)
#error "Build this demo for the RP2350B Arm target"
#endif

enum { CDI = 0, CCK = 1, CONFIG_CS = 2, CDO = 3, CRESET = 5 };

static void output(uint pin, bool value) {
    gpio_init(pin);
    gpio_put(pin, value);
    gpio_set_dir(pin, GPIO_OUT);
}

// Mode 0, MSB first, using the same wiring and trailing clocks as the Python loader.
static void send_byte(uint8_t byte) {
    for (unsigned mask = 0x80; mask != 0; mask >>= 1) {
        gpio_put(CDI, (byte & mask) != 0);
        busy_wait_us_32(1);
        gpio_put(CCK, true);
        busy_wait_us_32(1);
        gpio_put(CCK, false);
    }
}

static bool configure_fpga(void) {
    // Hold the link idle over configuration and keep the FPGA's CDO as an input.
    output(BUS_CSN_PIN, true);
    output(BUS_CLK_PIN, false);
    output(CRESET, false);
    gpio_init(CDO);
    gpio_init(BUS_CDONE_PIN);
    gpio_pull_up(BUS_CDONE_PIN);
    output(CONFIG_CS, false);
    output(CCK, false);
    output(CDI, false);
    sleep_us(10);
    gpio_put(CRESET, true);
    sleep_us(10);

    for (size_t i = 0; i < sizeof(zen_image); ++i) {
        send_byte(zen_image[i]);
    }
    for (unsigned i = 0; i < 10; ++i) {
        send_byte(0);
    }
    gpio_set_dir(CDI, GPIO_IN);
    gpio_set_dir(CCK, GPIO_IN);
    gpio_set_dir(CONFIG_CS, GPIO_IN);

    const absolute_time_t deadline = make_timeout_time_ms(100);
    while (!gpio_get(BUS_CDONE_PIN) && !time_reached(deadline)) {
        sleep_us(200);
    }
    return gpio_get(BUS_CDONE_PIN);
}

void zen_demo_run(void (*log_line)(const char *)) {
    char line[72];
    log_line("Zen FPGA demo: " ZEN_DEMO_LABEL);
    const bool done = configure_fpga();
    snprintf(line, sizeof(line), "Sent %lu bytes, CDONE = %u",
             (unsigned long)sizeof(zen_image), (unsigned)done);
    log_line(line);
    if (!done) {
        log_line("Configuration did not complete; check the FPGA target and image.");
        return;
    }

    if (ZEN_DEMO_MODE == 0) {
        log_line("Check the FPGA LEDs and buttons (or the behavior of your custom image).");
        return;
    }

    sleep_ms(5);
    bus_set_delay(16);  // Deliberately slower than the transport's default.
    bus_attach();
    if (!bus_link_ok()) {
        log_line("Zen Link ID mismatch; check the loaded image.");
    } else if (ZEN_DEMO_MODE == 1) {
        const uint8_t levels[] = {128, 30};
        uint8_t reply[2];
        bus_write_block(0x10, levels, sizeof(levels));
        bus_read_block(0x10, reply, sizeof(reply));
        snprintf(line, sizeof(line), "PWM readback: %u %u (expected 128 30)",
                 (unsigned)reply[0], (unsigned)reply[1]);
        log_line(line);
    } else {
        const uint8_t operands[] = {200, 100, 0};
        uint8_t reply[2];
        bus_write_block(0x10, operands, sizeof(operands));
        bus_read_block(0x20, reply, sizeof(reply));
        snprintf(line, sizeof(line), "ALU result: %u, carry: %u (expected 44, 1)",
                 (unsigned)reply[0], (unsigned)((reply[1] >> 1) & 1));
        log_line(line);
    }
    bus_detach();
}
