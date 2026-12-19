# Verify a real Zen board

This checklist separates a successful host build from an actual board result. Use the [tool setup](tools_setup_guide.md), save a [firmware backup](board_recovery.md), and work through the rows for your board. The checklist is for recording new runs; none of its hardware results are implied by the build checks.

## Onboarding test matrix

| Board / image | Toolchain(s) to try | Pass criteria |
| --- | --- | --- |
| R4 / `led-btn-R4.bin` | MicroPython, Arduino, Pico SDK | `CDONE = 1`; LEDs blink; the two FPGA buttons change pattern and speed. |
| R8 / `led-btn-R8.bin` | MicroPython, Arduino, Pico SDK | Same checks, using only the R8 image. |
| R4 / `zink-pwm.hex.bin` | MicroPython, Arduino, Pico SDK | `CDONE = 1`; the link ID replies; write `128` and `30` at `0x10`/`0x11`; read back both; observe distinct brightness levels. |
| R4 / `zink-alu.hex.bin` | MicroPython, Arduino, Pico SDK | `CDONE = 1`; the link ID replies; add `200 + 100`; read result `44` and carry `1`. |
| R4 / rebuilt `led-blink.hex.bin` | Efinity and one MCU toolchain | The baseline transitions roughly once per second; changing `HALF_CLKS` to `12_500_000` gives roughly four transitions per second. |

The checked-in PWM and ALU images target R4; they are not R8 test inputs. After a passing case, power-cycle once and confirm the expected startup behavior: automatic reload for native demos, or manual loader invocation unless MicroPython `main.py` was installed.

## Record a result

Keep the repository commit, board model and revision, firmware/tool versions, FPGA image name and SHA-256, and exact commands. Record each outcome separately as **build passed**, **board passed**, **failed**, or **not run**. Include the relevant serial output and what the LEDs or buttons did. If a test fails, note the last successful checkpoint from [Troubleshooting](troubleshooting.md).
