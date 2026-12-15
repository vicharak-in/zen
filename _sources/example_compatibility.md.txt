# Example compatibility

Start with the [catalog by difficulty](examples.md) for project links and descriptions. The table below shows what each project targets and what has been verified. It is **not** a claim that the listed tests were rerun on hardware for this documentation update.

- **Simulation:** `Pass` means a self-checking test passed locally or is reported by the example README. `Blocked` means the checked-in runner needs additional inputs. A dash means no passing result is established here.
- **FPGA build:** `Reported` means the project README reports an Efinity build. `Image` means a device-specific binary is checked in, without an Efinity build result cited here. Neither implies a fresh build or board test for this update.
- **Board result:** summarizes what the README reports. **Onboard only**, **loopback**, and **self-test** are narrower results than a test with the intended external equipment.

| Example directory (under `examples/`) | FPGA image target | Extra hardware for intended demo | Simulation | FPGA build | Reported board result |
| --- | --- | --- | --- | --- | --- |
| `aes-engine` | R4 | None for self-test | Pass; R8 configuration also simulated | Reported | R4 self-test |
| `breathing-led` | R4 | None | Pass | Reported | R4 |
| `button-debouncer` | R4 | None | Pass | Reported | R4 |
| `cordic` | R4 | None | Pass | Reported | R4 |
| `counter-4bit` | R4 | Optional logic analyzer or LEDs for header output | Pass | Reported | R4 onboard only |
| `dspi-pio-echo` | R4 | None | Pass | Reported | R4 |
| `i2c-led` | R4 | None for MCU demo | Pass | Reported | R4 |
| `led-blink` | R4 | None | Pass | Reported | R4 |
| `led-btn` | R4, R8 | None | — | Image | — |
| `led-reaction-timer` | R4 | Optional header indicators | Pass | Reported | R4 onboard only |
| `logic-gates` | R4 | Optional header wiring | Pass | Reported | R4 onboard only |
| `lzss-compressor` | R4 | None for RP2350 USB route | Pass | Image | — |
| `morse-blink` | R4 | None | Pass | Reported | R4 |
| `pll-oscillator` | R4 | Optional logic analyzer | Pass | Reported | R4 onboard only |
| `pmod-led-blink` | R4 | LED Pmod for external output | Pass | Reported | R4 onboard only |
| `pmod-led-patterns` | R4 | LED Pmod for external output | Pass | Reported | R4 onboard only |
| `protocol-translator/i2c-to-spi-bridge` | R4 | SPI peripheral or loopback jumper | Pass | Reported | R4 loopback |
| `protocol-translator/i2c-to-uart-bridge` | R4 | None when using the RP2350 as peer; see project wiring | Pass | Reported | R4 loopback/internal test |
| `protocol-translator/spi-to-i2c-bridge` | R4 | 3.3 V I²C peripheral and pull-ups | Pass | Reported | R4 with I²C device |
| `protocol-translator/spi-to-uart-bridge` | R4 | None for on-board test | Pass | Reported | R4 internal test |
| `protocol-translator/uart-to-i2c-bridge` | R4 | 3.3 V I²C peripheral and pull-ups | Pass | Reported | R4 with I²C device |
| `protocol-translator/uart-to-spi-bridge` | R4 | SPI peripheral or loopback jumper | Pass | Reported | R4 loopback |
| `pwm-4ch` | R4 | Optional LED Pmod or analyzer for header output | Pass | Reported | R4 onboard only |
| `quadrature-decoder` | R4 | Optional quadrature encoder; internal source is provided | Pass | Reported | R4 internal source |
| `spi-loopback-led` | R4 | None | Pass | Reported | R4 |
| `spi-to-usb` | R4 | External SPI controller for the intended demo | Pass | Reported | R4 with a separate internal test build |
| `stack-processor` | R4 | None | Pass | Reported | R4 |
| `tinyml-fpga` | R4 | None for digits; sensor for motion demo | Pass | Reported | R4 on earlier build; bundled image not retested |
| `uart-led` | R4 | None | Pass | Reported | R4 |
| `uart-sum` | R4 | None | Pass | Reported | R4 |
| `ultrasonic-sensor` | R4 | HC-SR04 and a level shifter or divider on echo | Pass | Reported | R4 loopback; no distance test |
| `usb-to-spi` | R4 | SPI peripheral or loopback jumper | Pass | Reported | R4 loopback/internal test |
| `vector4-cpu` | R4 | None | Pass | Reported | R4 |
| `vector8-cpu` | R4 | None | Pass | Reported | R4 |
| `zen-handheld/fpga/chess` | R4 | ILI9341 TFT for handheld display | Directed computer-turn test | Image | — |
| `zen-handheld/fpga/flight` | R4 | ILI9341 TFT for handheld display | Pass | Image | — |
| `zen-handheld/fpga/menu` | R4 | ILI9341 TFT for handheld display | — | Image | — |
| `zen-handheld/fpga/runner` | R4 | ILI9341 TFT for handheld display | Blocked (Python model missing) | Image | — |
| `zen-handheld/fpga/tetris` | R4 | ILI9341 TFT for handheld display | Blocked (Python model missing) | Image | — |
| `zink-alu` | R4 | None | Pass | Reported | R4 over Zen Link |
| `zink-pwm` | R4 | None | Pass | Reported | R4 over Zen Link |

Use the [board validation checklist](board_validation.md) to record a fresh result with the board revision and firmware version.
