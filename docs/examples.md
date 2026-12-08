# Choose an example

Pick one based on what you want to learn, then check its FPGA target and wiring requirements. Most example folders provide RTL, the Efinity project and peripherals, a testbench, and an image. Not all examples have the same hardware coverage. A testbench pass isn't a claim that a bitstream will run on either board.

| If you want to… | Start here | What it demonstrates |
| --- | --- | --- |
| Verify LEDs and buttons on R4 or R8 | [LED/Button bring-up](https://github.com/vicharak-in/zen/tree/dev/examples/led-btn) | Start with the [first design tutorial](getting_started.md) and a device-matched prebuilt image. |
| Read, simulate, and edit a small FPGA-only design | [LED Blink](https://github.com/vicharak-in/zen/tree/dev/examples/led-blink) | Follow [the build tutorial](generating_your_first_bitstream.md) to change the rate of the R4 design. |
| Write registers from MicroPython | [Zen Link PWM](https://github.com/vicharak-in/zen/tree/dev/examples/zink-pwm) | Set LED duty cycles using the [MicroPython tutorial](micropython_and_zen_link.md). |
| Write operands and read results | [Zen Link ALU](https://github.com/vicharak-in/zen/tree/dev/examples/zink-alu) | An 8-bit ALU with flags exposed as status registers. |
| Bridge peripherals | [Protocol Translators](https://github.com/vicharak-in/zen/tree/dev/examples/protocol-translator) | Six bridges between I²C, SPI, and UART. Some require external loopback or test wiring. |
| Explore FPGA CPUs | [Vector4](https://github.com/vicharak-in/zen/tree/dev/examples/vector4-cpu), [Vector8](https://github.com/vicharak-in/zen/tree/dev/examples/vector8-cpu), [Stack Processor](https://github.com/vicharak-in/zen/tree/dev/examples/stack-processor) | Small processor datapaths and MCU-driven demos. |
| Try a larger accelerator | [AES](https://github.com/vicharak-in/zen/tree/dev/examples/aes-engine), [LZSS](https://github.com/vicharak-in/zen/tree/dev/examples/lzss-compressor), [TinyML](https://github.com/vicharak-in/zen/tree/dev/examples/tinyml-fpga) | Host or MCU code driving hardware compute. Follow each project's own dependency and test instructions. |
| Build a handheld project | [Zen Handheld source](https://github.com/vicharak-in/zen/tree/dev/examples/zen-handheld) | Menu, games, and demos with an SPI TFT. The current deployment script is `deploy.ps1`; some simulation inputs are missing from the checkout. |

Once you can run a blinker, try a counter or button debouncer to practice synchronous RTL. Move on to Pmod or sensors when you want to wire up external I/O. If your goal is a host-controlled peripheral, start with PWM and ALU before studying the more complex UART, SPI, and USB examples. Browse the [full source catalog](https://github.com/vicharak-in/zen/tree/dev/examples) for these projects.

## Read an example before running it

Look in the example README for its FPGA target, required wiring, simulated and tested functions, and expected output. Check `.xml` for the actual Efinity device, `.peri.xml` for the peripherals, and the example's register map for any firmware-assisted demo. A script in `firmware/RP2350/` is intended for the board; a tool in `firmware/pc-tools/` runs on the computer. Some examples use both.

Run a provided test before changing the design. Use Bash for shell runners and Python for cocotb runners:

```bash
bash examples/led-blink/sim/run-sim.sh
python examples/zink-alu/sim/run-sim.py
```

See [Set up your tools](tools_setup_guide.md) for dependencies and [Designing RTL for Zen](verilog_style_guide.md) when you're ready to start a project of your own.
