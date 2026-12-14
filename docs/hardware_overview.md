# Board architecture and compatibility

| Feature | Zen R4 | Zen R8 |
| --- | --- | --- |
| FPGA | Efinix Trion T4F81 | Efinix Trion T8F81 |
| Microcontroller | RP2350B | RP2350B |
| Onboard oscillator | 50 MHz | 50 MHz |
| FPGA–MCU interface | 8 data lines, clock, chip select | 8 data lines, clock, chip select |
| Board interfaces | USB Type-C, JTAG, ZEP | USB Type-C, JTAG, ZEP |
| First prebuilt demo | `led-btn-R4.bin` | `led-btn-R8.bin` |

The shared PCB layout does not make bitstreams interchangeable. Treat **device selection**, **pin assignments**, **timing**, and **board testing** as separate checks for a port. R8 has more FPGA resources, but most checked-in example projects target R4. In particular, an R8 setting tested in simulation is not a prebuilt R8 image. The [LED/button example](https://github.com/vicharak-in/zen/tree/dev/examples/led-btn) supplies distinct files for both boards.

## Clock path and onboard I/O

The standard R4 examples take the 50 MHz oscillator on `GPIOL_20` through an FPGA PLL. The oscillator frequency is only the starting point; the PLL can give the logic a different **fabric clock**. Check the clock output in `.peri.xml`, the period in `.sdc`, and any RTL counters or baud-rate dividers that depend on that clock. For example, a 50 MHz clock corresponds to a 20 ns period, while a 25 MHz clock corresponds to 40 ns. Some examples run the Zen Link endpoint and their application logic on different clocks.

The standard R4 wrappers use two active-low LEDs and two active-low buttons. Driving an LED pin low lights it; pressing a button pulls its input low. See [Zen pinouts](pinouts.md) for the corresponding pads.

## Shared pins have two jobs

1. **Configuration:** GPIO 0–3 participate in passive-SPI loading. The RP2350B drives `CRESET` to start configuration and reads `CDONE` to check the FPGA status.
2. **Normal operation:** a configured FPGA design can use GPIO 0–3 as the upper four Zen Link data bits. Load the FPGA before calling `fpga.init()`.
3. **Reconfiguration:** stop your script's Zen Link traffic and call `fpga.deinit()` before running the loader from the same session. After configuration, attach the link again if the new image supports it.

The [Zen Expansion Port (ZEP)](zep.md) brings MCU and FPGA signals out to carrier boards and add-on Hats. Its guide includes the {ref}`mechanical drawing <zep-mechanical>` for board dimensions and connector spacing. For signal assignments, see the {ref}`ZEP pinout diagram <zep-pinout>`.
