# Zen

**[Read the Zen Developer Guide](https://vicharak-in.github.io/zen/)** · [Run your first design](https://vicharak-in.github.io/zen/getting_started.html)

![BOARD Image](./assets/zen.jpg)

> **Work in Progress:** This repository is under active development. Hardware documentation, examples, bitstreams, and APIs are still evolving and may change before the first stable release.

**Zen** is Vicharak's next-generation FPGA + microcontroller development board family, pairing an **Efinix Trion** FPGA with a **Raspberry Pi RP2350B** microcontroller over a high-speed 10-wire parallel interconnect (**Zen Link**). Built as the successor to Vicharak's [Shrike](https://github.com/vicharak-in/shrike) family, Zen is designed for makers, students, and engineers building real-time hardware accelerators, protocol bridges, soft CPUs, and standalone FPGA applications.

[Documentation](https://vicharak-in.github.io/zen/) • [Zen Link (`zink`)](#zen-link-zink) • [Quick Start](#quick-start) • [Examples](#examples) • [Contributing](CONTRIBUTING.md) • [Community](#community)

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

**Zen Link** (`zink/`) is a lightweight, 10-wire parallel register and user bus connecting the RP2350B and the Trion FPGA. The FPGA samples the link pins in its fabric clock domain (~180 LUT4 / 124 FF on T4F81, ~2.3 MB/s measured burst throughput). From MicroPython on the RP2350B:

```python
import fpga

fpga.init()
fpga.link_ok()          # Verify link ID (0x5A / 0xA5)
fpga.write(0x10, 0x01)  # Write CTRL0 (e.g., turn on LED1)
val = fpga.read(0x20)   # Read STAT0 (e.g., onboard buttons)
```

See the [Zen Link guide](https://vicharak-in.github.io/zen/zen_link.html), [Protocol Specification](zink/docs/PROTOCOL.md), and [Integration Guide](zink/docs/USING_ZINK.md) to connect your own RTL design.

## ZEP (Zen Expansion Port)

**ZEP** is a custom expansion port standard created by Vicharak for the Zen family. It is an open standard that you can adopt in open-source or closed-source carrier boards and add-on Hats, provided the interface retains the **ZEP** name. Official and community ZEP Hats are planned alongside the Zen platform.

## Quick Start

For MicroPython, install the [Zen RP2350B UF2](bring-up/mcu/micropython/README.md), copy your board's bitstream, and call `zen.flash("design.bin")`. The loader is built into the firmware; PCB R0.1 uses the `revision="R0.1"` option.

Follow [Run your first design](https://vicharak-in.github.io/zen/getting_started.html) to load an LED/button design on R4 or R8 using MicroPython, Arduino, or the Raspberry Pi Pico SDK. Then [build and modify an FPGA design](https://vicharak-in.github.io/zen/generating_your_first_bitstream.html) or [control the FPGA over Zen Link](https://vicharak-in.github.io/zen/micropython_and_zen_link.html) on R4. If a step fails, check [Troubleshooting](https://vicharak-in.github.io/zen/troubleshooting.html).

## Repository Structure

```text
zen/
├── assets/          # Board photos and pinout diagrams
├── bring-up/        # Hardware bring-up FPGA designs, errata, and RP2350B flash loader
├── docs/            # Sphinx guides, hardware overview, and pinouts
├── examples/        # FPGA, Zen Link, protocol, CPU, ML, and handheld examples
├── zink/            # Zen Link IP (Verilog RTL, RP2350B C/MicroPython driver, cocotb tests)
├── CONTRIBUTING.md  # Contribution guide, layout standard, and kebab-case naming rules
├── LICENSE.md       # Software license (Apache-2.0)
└── LICENSE_HW.md    # Hardware license (CERN-OHL-1.2)
```

## Examples

Browse [examples by difficulty](https://vicharak-in.github.io/zen/examples.html), from LED blink and PWM to protocol bridges, processors, and handheld projects. Check the example's board target before loading a bitstream.

## Documentation

- [Hardware Overview](https://vicharak-in.github.io/zen/hardware_overview.html) and [Zen Pinouts](https://vicharak-in.github.io/zen/pinouts.html)
- [Tools Setup](https://vicharak-in.github.io/zen/tools_setup_guide.html)
- [Zen Link Protocol Specification](zink/docs/PROTOCOL.md) and [Integration Guide](zink/docs/USING_ZINK.md)
- [Build the Sphinx documentation locally](docs/README.md#build-locally)

## Contributing

Contributions are welcome—whether you're adding an example, fixing an RTL or firmware bug, or improving docs. Please read [CONTRIBUTING.md](CONTRIBUTING.md) for the standard example layout, `kebab-case` naming conventions, and hardware checklist before opening a pull request.

## Community

- **Discord** — [Join the Vicharak Discord](https://discord.com/invite/EhQy97CQ9G)
- **Forum** — [discuss.vicharak.in](https://discuss.vicharak.in/)
- **Twitter / X** — [@Vicharak_In](https://x.com/Vicharak_In)

## License

### Software

This project's software (MicroPython, C drivers, host tools, and scripts) is licensed under the **Apache-2.0** license. See [LICENSE.md](LICENSE.md) for details.

### Hardware

This project's hardware designs (HDL/RTL, schematics, PCB files, and constraints) are licensed under the **CERN Open Hardware License v1.2**. See [LICENSE_HW.md](LICENSE_HW.md) for details. Check individual example READMEs for licensing notices on ported code.
