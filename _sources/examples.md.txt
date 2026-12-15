# Examples by difficulty

Start with an example that matches what you want to learn. The levels reflect the amount of RTL, firmware, and wiring you'll need to understand. A simple circuit can still require external hardware, so read the linked project's wiring and test notes before loading it. Most images target **Zen R4**; the LED/Button Bring-up example has separate R4 and R8 files.

See [Example compatibility](example_compatibility.md) for FPGA targets, additional hardware, and reported verification.

| Level | Start here if you want to… |
| --- | --- |
| [Beginner](#beginner) | Get LEDs, buttons, counters, and basic Zen Link operations working. |
| [Intermediate](#intermediate) | Use serial protocols, sensors, or FPGA-to-MCU data paths. |
| [Advanced](#advanced) | Explore processors, accelerators, and multi-image handheld projects. |

(beginner)=
## Beginner

| Example | What you'll learn |
| --- | --- |
| [LED/Button Bring-up](https://github.com/vicharak-in/zen/tree/dev/examples/led-btn) | Load a device-matched image, then use two buttons to change the LEDs' pattern and speed. Follow [Run your first design](getting_started.md). |
| [LED Blink](https://github.com/vicharak-in/zen/tree/dev/examples/led-blink) | Divide a fast fabric clock into a visible blink and handle an active-low output. The [source-build tutorial](generating_your_first_bitstream.md) walks through changing its rate. |
| [Breathing LED](https://github.com/vicharak-in/zen/tree/dev/examples/breathing-led) | Vary the PWM duty over time to fade an LED in and out. |
| [Button Debouncer](https://github.com/vicharak-in/zen/tree/dev/examples/button-debouncer) | Wait for a mechanical button to settle before updating the corresponding LED. |
| [4-bit Counter](https://github.com/vicharak-in/zen/tree/dev/examples/counter-4bit) | Build an up/down counter, reset it with a button, and observe its outputs on header pins and an onboard LED. |
| [Logic Gates](https://github.com/vicharak-in/zen/tree/dev/examples/logic-gates) | Compare basic combinational logic functions and observe their output levels. |
| [Reaction Timer](https://github.com/vicharak-in/zen/tree/dev/examples/led-reaction-timer) | Combine buttons, a timed LED cue, and a state machine to measure reaction time. |
| [PLL Oscillator](https://github.com/vicharak-in/zen/tree/dev/examples/pll-oscillator) | Route the oscillator through the FPGA PLL and observe divided clocks on LEDs or a logic analyzer. |
| [Pmod LED Blink](https://github.com/vicharak-in/zen/tree/dev/examples/pmod-led-blink) | Drive external LED outputs using a clock divider; verify the header assignments before connecting a Pmod. |
| [Pmod LED Patterns](https://github.com/vicharak-in/zen/tree/dev/examples/pmod-led-patterns) | Generate patterns across several LED outputs instead of toggling a single pin. |
| [4-channel PWM](https://github.com/vicharak-in/zen/tree/dev/examples/pwm-4ch) | Generate four PWM outputs from a shared counter and compare their duty cycles. |
| [Zen Link PWM](https://github.com/vicharak-in/zen/tree/dev/examples/zink-pwm) | Set the two onboard LEDs' brightness by writing FPGA control registers. Try it in the [Zen Link tutorial](micropython_and_zen_link.md). |
| [Zen Link ALU](https://github.com/vicharak-in/zen/tree/dev/examples/zink-alu) | Send two operands and an opcode to an 8-bit ALU, then read its result and flags. |

(intermediate)=
## Intermediate

### Peripherals and data paths

| Example | What you'll learn |
| --- | --- |
| [Dual-SPI PIO Echo](https://github.com/vicharak-in/zen/tree/dev/examples/dspi-pio-echo) | Use RP2350 PIO to send bytes over a two-lane SPI connection and read the FPGA's echo. |
| [I²C LED](https://github.com/vicharak-in/zen/tree/dev/examples/i2c-led) | Model open-drain signaling and drive an FPGA I²C target whose registers control an LED. |
| [Morse Blink](https://github.com/vicharak-in/zen/tree/dev/examples/morse-blink) | Send characters through Zen Link and a UART bridge, then watch the FPGA emit the corresponding Morse pulses. |
| [Quadrature Decoder](https://github.com/vicharak-in/zen/tree/dev/examples/quadrature-decoder) | Decode two phase-shifted inputs into a direction and position count and report them to the MCU. |
| [SPI Loopback LED](https://github.com/vicharak-in/zen/tree/dev/examples/spi-loopback-led) | Send bytes over the Zen Link byte port, check their loopback response, and observe the LED status. |
| [SPI to USB](https://github.com/vicharak-in/zen/tree/dev/examples/spi-to-usb) | Receive data from an external SPI master in the FPGA and pass it through the RP2350B to USB. |
| [UART LED](https://github.com/vicharak-in/zen/tree/dev/examples/uart-led) | Carry MCU commands across Zen Link to a UART-controlled LED circuit in the FPGA. |
| [UART Sum](https://github.com/vicharak-in/zen/tree/dev/examples/uart-sum) | Send two bytes through a UART-over-Zen-Link bridge and receive their 8-bit sum. |
| [Ultrasonic Sensor](https://github.com/vicharak-in/zen/tree/dev/examples/ultrasonic-sensor) | Measure a trigger-to-echo interval and light an LED when an object is in range. Level-shift the HC-SR04's 5 V echo output. |
| [USB to SPI](https://github.com/vicharak-in/zen/tree/dev/examples/usb-to-spi) | Send bytes from the host through the RP2350B to an FPGA SPI master and collect the peripheral's reply. |

### Protocol translators

These are separate projects in the [protocol-translator collection](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator). Check direction, pin assignments, and pull-ups for the individual project.

| Example | What you'll learn |
| --- | --- |
| [I²C to SPI](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/i2c-to-spi-bridge) | Accept writes from an I²C controller, issue SPI transfers, and return the received bytes on I²C reads. |
| [I²C to UART](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/i2c-to-uart-bridge) | Exchange buffered data between an I²C controller and a UART peer. |
| [SPI to I²C](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/spi-to-i2c-bridge) | Accept commands as an SPI target and issue I²C transactions to a peripheral. |
| [SPI to UART](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/spi-to-uart-bridge) | Move bytes between an SPI controller and an asynchronous UART connection. |
| [UART to I²C](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/uart-to-i2c-bridge) | Send I²C commands and receive peripheral data over a UART command interface. |
| [UART to SPI](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator/uart-to-spi-bridge) | Start SPI transfers from UART commands and return the SPI reply on UART. |

(advanced)=
## Advanced

### Processors and accelerators

| Example | What you'll learn |
| --- | --- |
| [AES Engine](https://github.com/vicharak-in/zen/tree/dev/examples/aes-engine) | Explore an AES-128 RTL datapath, UART command parser, and dual-clock bridge. The R8 configuration is simulation-only. |
| [CORDIC](https://github.com/vicharak-in/zen/tree/dev/examples/cordic) | Run fixed-point trigonometric and arithmetic operations in RTL and compare results with a software reference. |
| [LZSS Compressor](https://github.com/vicharak-in/zen/tree/dev/examples/lzss-compressor) | Follow a hardware compression and decompression pipeline end to end, from host file transfer to FPGA output. |
| [Stack Processor](https://github.com/vicharak-in/zen/tree/dev/examples/stack-processor) | Feed instructions from the RP2350B to a stack-based machine with a block-RAM stack. |
| [TinyML FPGA](https://github.com/vicharak-in/zen/tree/dev/examples/tinyml-fpga) | Load an int8 model and input over Zen Link, run a small neural network in the FPGA, and read the inference result. |
| [Vector4 CPU](https://github.com/vicharak-in/zen/tree/dev/examples/vector4-cpu) | Load and run a program on a compact 4-bit processor through the MCU. |
| [Vector8 CPU](https://github.com/vicharak-in/zen/tree/dev/examples/vector8-cpu) | Explore an 8-bit CPU datapath and an MCU-driven program-loading workflow. |

### Zen Handheld

The [handheld project](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld) uses the RP2350B to switch FPGA bitstreams and draw to an SPI TFT. Read `deploy.ps1` for the current deployment layout; some game simulations refer to model files that aren't in the checkout.

| Project | What you'll learn |
| --- | --- |
| [Menu](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld/fpga/menu) | Read onboard buttons over Zen Link and let the MCU launcher select the next FPGA image. |
| [Tetris](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld/fpga/tetris) | Implement piece movement, board state, and line clearing in FPGA logic; leave rendering to the MCU. |
| [Runner](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld/fpga/runner) | Combine a level ROM, collision detection, and game state, then expose that state to an MCU renderer. |
| [Chess](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld/fpga/chess) | Split the work between an FPGA legal-move generator and an RP2350B chess search. |
| [Flight](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld/fpga/flight) | Use fixed-point CORDIC and FPGA vertex transforms, then compare the hardware output with Python vectors. |

## Before running an example

Confirm the device in `.xml`, check the peripheral assignments in `.peri.xml`, and read the project's requirements for external wiring or firmware. Scripts under `firmware/RP2350/` run on the board; scripts under `firmware/pc-tools/` run on the computer. If the example ships a simulation, run it before changing the design. See [Set up your tools](tools_setup_guide.md) for simulator dependencies.
