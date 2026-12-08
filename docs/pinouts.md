# Zen Pinouts

Use this page when wiring a board wrapper in Efinity or checking why an existing design doesn't respond. **RP2350B GPIO**, **FPGA package ball**, and **Efinity pad** are three different names for points on the same connection. Use the pad name in Interface Designer and the GPIO number in MicroPython or MCU code. These tables do not enumerate the ZEP or general-purpose headers.

## Internal Zen Link wiring

| Signal | RP2350B GPIO | T4F81 ball | Efinity pad | Direction |
| --- | ---: | --- | --- | --- |
| D0 | 24 | G5 | `GPIOL_00` | Bidirectional |
| D1 | 25 | G4 | `GPIOL_03` | Bidirectional |
| D2 | 26 | J3 | `GPIOL_05` | Bidirectional |
| D3 | 27 | G3 | `GPIOL_07` | Bidirectional |
| D4 | 0 | F4 | `GPIOL_04` | Bidirectional |
| D5 | 1 | H4 | `GPIOL_02` | Bidirectional |
| D6 | 2 | J4 | `GPIOL_01` | Bidirectional |
| D7 | 3 | H3 | `GPIOL_06` | Bidirectional |
| CLK | 28 | J2 | `GPIOL_09` | MCU → FPGA |
| CS_N | 29 | H2 | `GPIOL_10` | MCU → FPGA |

For T4F81, use `GPIOL_09` for clock ball J2 even if an older drawing shows `GPIOL_08`. GPIO 0–3 double as FPGA configuration SPI pins. Configure the FPGA before using them for Zen Link. The configuration sideband signals are `CDONE` (GPIO 4) and `CRESET` (GPIO 5); neither is counted among the ten link wires.

![Zen Link wiring diagram; use the table above for the T4F81 clock pad](../assets/docs/zen_link_pinouts.png)

In a custom FPGA wrapper, connect data using matching `link_d_in`, `link_d_out`, and `link_d_oe` lanes. The RP2350B owns the bus during the header and writes; only the FPGA drives it during the read response. Keep the output enables connected rather than treating the bus as eight always-driven outputs. See the [Zen Link reference](zen_link.md) for turnaround timing.

## Onboard FPGA I/O (R4)

| Signal | Efinity pad | Use |
| --- | --- | --- |
| Oscillator | `GPIOL_20` | 50 MHz clock input |
| LED 1 | `GPIOL_13` | Active-low output |
| LED 2 | `GPIOL_14` | Active-low output |
| Button 1 | `GPIOR_15` | Active-low input, weak pull-up |
| Button 2 | `GPIOR_16` | Active-low input, weak pull-up |

When checking a new project, match the top-level signal names to `.peri.xml`, verify the direction of each port, and confirm the PLL input and output clocks. Set button pins as inputs: pressing a button connects its net to ground. Verify voltage levels before connecting external hardware; for example, shift a 5 V HC-SR04 echo down before connecting it to a 3.3 V FPGA input.
