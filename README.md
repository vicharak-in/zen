# Zen 

![BOARD Image](./assets/zen.jpg)

> **Work in Progress:** This repository is under active development. Hardware documentation, examples, bitstreams, and APIs are still evolving and may change before the first stable release.

**Zen** is Vicharak's next-generation FPGA + microcontroller development board family, pairing an **Efinix Trion** FPGA with a **Raspberry Pi RP2350B** microcontroller over a high-speed 10-wire parallel interconnect (**Zen Link**). Built as the successor to Vicharak's [Shrike](https://github.com/vicharak-in/shrike) family, Zen is designed for makers, students, and engineers building real-time hardware accelerators, protocol bridges, soft CPUs, and standalone FPGA applications.

[Documentation](#documentation) • [Zen Link (`zink`)](#zen-link-zink) • [Quick Start](#quick-start) • [Examples](#examples) • [Contributing](https://www.google.com/search?q=./CONTRIBUTING.md) • [Community](#community)

## Board Family

Both boards share the exact same PCB and pin-to-pin footprint—only the FPGA density differs:

| Feature | Zen R4 | Zen R8 |
| --- | :---: | :---: |
| **FPGA** | Efinix Trion T4F81 | Efinix Trion T8F81 |
| **Host MCU** | RP2350B | RP2350B |
| **FPGA ↔ MCU Interface** | 10-bit Parallel Bus (Zen Link) | 10-bit Parallel Bus (Zen Link) |
| **Onboard Clock** | 50 MHz Oscillator | 50 MHz Oscillator |
| **QSPI Flash** | Up to 128 MB | Up to 128 MB |
| **User LEDs** | 3 | 3 |
| **User Buttons** | 2 | 2 |
| **Breadboard Compatible** | ✅ | ✅ |
| **JTAG** | ✅ | ✅ |
| **USB Type-C (Power & Programming)** | ✅ | ✅ |
| **ZEP (Zen Expansion Port)** | ✅ | ✅ |

## Zen Link (`zink`)

**Zen Link** (`zink/`) is a lightweight, 10-wire parallel register and user bus connecting the RP2350B and the Trion FPGA without clock-domain crossing overhead (~180 LUT4 / 124 FF on T4F81, ~2.3 MB/s measured burst throughput). From MicroPython on the RP2350B:

```python
import fpga

fpga.init()
fpga.link_ok()          # Verify link ID (0x5A / 0xA5)
fpga.write(0x10, 0x01)  # Write CTRL0 (e.g., turn on LED1)
val = fpga.read(0x20)   # Read STAT0 (e.g., onboard buttons)
```

See the [Zen Link README](https://www.google.com/search?q=./zink/README.md), [Protocol Specification](https://www.google.com/search?q=./zink/docs/PROTOCOL.md), and [Integration Guide](https://www.google.com/search?q=./zink/docs/USING_ZINK.md) to connect your own RTL design.

## ZEP (Zen Expansion Port)

**ZEP** is a custom expansion port standard created by Vicharak for the Zen family. It is an open standard that you can adopt in open-source or closed-source carrier boards and add-on Hats, provided the interface retains the **ZEP** name. Official and community ZEP Hats are planned alongside the Zen platform.

## Quick Start

1. **Install tools:** Install [Efinity IDE](https://www.efinixinc.com/support/) (to build RTL from source) and `mpremote` (`pip install mpremote`) for RP2350B MicroPython access.
2. **Copy a pre-built bitstream** (and `zink/mcu/fpga.mpy` if the example uses Zen Link) to the board:
   ```bash
   python -m mpremote cp examples/zink-pwm/bitstream/zink-pwm.hex.bin :
   python -m mpremote cp zink/mcu/fpga.mpy :
   ```
3. **Load the FPGA** using the repository's passive-SPI loader (`bring-up/mcu/rp_fpga_flash.py`): set `FILE_NAME` to your `.hex.bin` filename, copy it as `main.py`, and run:
   ```bash
   python -m mpremote cp bring-up/mcu/rp_fpga_flash.py :main.py
   python -m mpremote exec "import main"
   ```
   Confirm `CDONE = 1` in the output.
4. **Run the example firmware** (for MCU-assisted examples):
   ```bash
   python -m mpremote run examples/zink-pwm/firmware/RP2350/zink-pwm.py
   ```

## Repository Structure

```text
zen/
├── assets/          # Board photos and pinout diagrams
├── bring-up/        # Hardware bring-up FPGA designs, errata, and RP2350B flash loader
├── docs/            # Pinouts and hardware documentation
├── examples/        # 37 ready-to-run FPGA, Zen Link, protocol, CPU, ML, and handheld examples
├── zink/            # Zen Link IP (Verilog RTL, RP2350B C/MicroPython driver, cocotb tests)
├── CONTRIBUTING.md  # Contribution guide, layout standard, and kebab-case naming rules
├── LICENSE.md       # Software license (Apache-2.0)
└── LICENSE_HW.md    # Hardware license (CERN-OHL-1.2)
```

## Examples

Every standard example under `examples/` includes Verilog RTL, Efinity project/pinout files, SDC timing constraints, simulation testbenches, and a pre-built `.hex.bin` bitstream:

## Documentation

- [Zen Pinouts](https://www.google.com/search?q=./docs/pinouts.md)
- [Zen Link Protocol Specification](https://www.google.com/search?q=./zink/docs/PROTOCOL.md)
- [Integrating Your Design with Zen Link](https://www.google.com/search?q=./zink/docs/USING_ZINK.md)
- [Contributing Guide](https://www.google.com/search?q=./CONTRIBUTING.md)

## Contributing

Contributions are welcome—whether you're adding an example, fixing an RTL or firmware bug, or improving docs. Please read [CONTRIBUTING.md](https://www.google.com/search?q=./CONTRIBUTING.md) for the standard example layout, `kebab-case` naming conventions, and hardware checklist before opening a pull request.

## Community

- **Discord** — [Join the Vicharak Discord](https://discord.com/invite/EhQy97CQ9G)
- **Forum** — [discuss.vicharak.in](https://discuss.vicharak.in/)
- **Twitter / X** — [@Vicharak_In](https://x.com/Vicharak_In)

## License

### Software

This project's software (MicroPython, C drivers, host tools, and scripts) is licensed under the **Apache-2.0** license. See [LICENSE.md](https://www.google.com/search?q=./LICENSE.md) for details.

### Hardware

This project's hardware designs (HDL/RTL, schematics, PCB files, and constraints) are licensed under the **CERN Open Hardware License v1.2**. See [LICENSE\_HW.md](https://www.google.com/search?q=./LICENSE_HW.md) for details.