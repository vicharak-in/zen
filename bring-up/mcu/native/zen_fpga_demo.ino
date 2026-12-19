#include "zen_demo.h"

static void serial_line(const char *line) {
    Serial.println(line);
}

void setup() {
    Serial.begin(115200);
    const unsigned long start = millis();
    while (!Serial && millis() - start < 10000) {
        delay(10);
    }
    zen_demo_run(serial_line);
}

void loop() {
    delay(1000);
}
