#include <stdio.h>

#include "pico/stdio_usb.h"
#include "pico/stdlib.h"
#include "zen_demo.h"

static void usb_line(const char *line) {
    puts(line);
}

int main(void) {
    stdio_init_all();
    const absolute_time_t deadline = make_timeout_time_ms(10000);
    while (!stdio_usb_connected() && !time_reached(deadline)) {
        sleep_ms(10);
    }
    zen_demo_run(usb_line);
    while (true) {
        sleep_ms(1000);
    }
}
