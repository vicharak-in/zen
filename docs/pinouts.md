# Zen Pinouts

## Board-edge pinout

Face the component side with USB-C at the top. Read each row straight across: **GPIO** numbers belong to the RP2350B, while **R-xx** and **L-xx** are the FPGA bank labels printed on the PCB. For example, the first row below the upper ground pins is **GPIO 6** on the left and **GPIO 17** on the right.

```{figure} ../assets/docs/zen-board-edge-pinout.svg
:alt: Top-view Zen edge-pin diagram, USB-C up, showing power, ground, MCU GPIO and FPGA bank labels down both sides
:width: 720px

The colored labels point to the edge pads on the **V1.0 R0.2** board drawing from the Zen pinout PDF. For another revision, check its silkscreen and schematic.
```

{download}`Download the Zen board pinout (PDF) <../assets/docs/zen-pinout-reference.pdf>` · {download}`Open the full-size diagram (SVG) <../assets/docs/zen-board-edge-pinout.svg>`

**Reading the PDF:** its upper table reverses the GPIO columns relative to the USB-C-up drawing and lists `3V3` on both sides of row 1. The board silkscreen shows `VIN` at upper left and `3V3` at upper right. Check your board revision before connecting power.

(zep-pinout)=
## ZEP expansion port

Locate the two parallel connectors near the bottom of the component-side drawing. Each connector is numbered **1–16**, beginning at its triangular pin-1 mark. On the right connector, `MCU_0` through `MCU_9` are **ZEP signal names**, not RP2350B GPIO numbers. For example, right pin 2 (`MCU_0`) connects to RP2350B **GPIO 34**; right pin 8 (`MCU_6`) connects to **GPIO 44**.

```{figure} ../assets/docs/zep-expansion-pinout.svg
:alt: ZEP left and right connector pin assignments, including FPGA bank names, MCU aliases, RP2350B GPIOs and supply pins
:width: 720px

Both connectors have `3V3` at pin 1, `GND` at pin 15 and `VIN` at pin 16. MCU aliases are from the expansion sheet; GPIO numbers are from the Zen board sheet.
```

{download}`Download the ZEP expansion pinout (PDF) <../assets/docs/zep-pinout-reference.pdf>` · {download}`Open the full-size diagram (SVG) <../assets/docs/zep-expansion-pinout.svg>`

Designing a carrier board? See the {ref}`dimensioned mechanical drawing <zep-mechanical>` for connector pitch and placement.

## Internal Zen Link wiring

These are the connections **between the MCU and the FPGA**. In MicroPython or MCU code, use the RP2350B GPIO number. In Efinity Interface Designer, use the pad name for your FPGA package.

| Link signal | RP2350B GPIO | T4F81 ball | Efinity pad | Link direction | Also used during configuration |
| --- | ---: | --- | --- | --- | --- |
| D0 | 24 | G5 | `GPIOL_00` | Bidirectional | — |
| D1 | 25 | G4 | `GPIOL_03` | Bidirectional | — |
| D2 | 26 | J3 | `GPIOL_05` | Bidirectional | — |
| D3 | 27 | G3 | `GPIOL_07` | Bidirectional | — |
| D4 | 0 | F4 | `GPIOL_04` | Bidirectional | SPI SI |
| D5 | 1 | H4 | `GPIOL_02` | Bidirectional | SPI SCLK |
| D6 | 2 | J4 | `GPIOL_01` | Bidirectional | SPI CS |
| D7 | 3 | H3 | `GPIOL_06` | Bidirectional | SPI SO |
| CLK | 28 | J2 | `GPIOL_09` | MCU → FPGA | — |
| CS_N | 29 | H2 | `GPIOL_10` | MCU → FPGA | — |

For T4F81, use `GPIOL_09` for clock ball J2 even if an older drawing shows `GPIOL_08`. GPIO 0–3 double as FPGA configuration SPI pins. Configure the FPGA before using them for Zen Link. The configuration sideband signals are `CDONE` (GPIO 4) and `CRESET` (GPIO 5); neither is counted among the ten link wires.

| Dedicated signal | RP2350B GPIO | Function |
| --- | ---: | --- |
| `CDONE` | 4 | FPGA configuration-done input to the MCU |
| `CRESET_N` | 5 | Active-low FPGA configuration reset from the MCU |
| `TCK` | 30 | JTAG clock |
| `TDI` | 31 | JTAG data in |
| `TMO` (label on the V0.1 link sheet) | 32 | Dedicated JTAG connection |
| `TMS` | 33 | JTAG mode select |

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
