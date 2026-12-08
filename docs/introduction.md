# How Zen works

On Zen, writing Python and writing Verilog solve different parts of the same problem. Python runs instructions on the RP2350B microcontroller. Verilog describes the circuit that the Trion FPGA will implement. A Python loop can send an occasional brightness setting; the FPGA can generate the resulting PWM waveform continuously at its fabric clock rate.

## Follow an image from your computer to the FPGA

```text
Verilog + pin assignments + timing constraints
                    │  Efinity builds from these files
                    ▼
          Bitstream on your computer
                    │  mpremote copies it over USB
                    ▼
          File on the RP2350B filesystem
                    │  the loader streams it over passive SPI
                    ▼
          Configured FPGA running your circuit
```

You can start at the bitstream step with an image from the repository. Copying the file doesn't configure the FPGA: the RP2350B must still run the loader. A file stored on the RP2350B survives a power cycle; the running FPGA configuration does not.

## Decide how much the MCU should do

| Design | What the FPGA does | What the RP2350B does |
| --- | --- | --- |
| LED/button demo | Debounces buttons and generates LED patterns | Loads the image, then has no role in running the patterns |
| Zen Link PWM | Generates the pulses that set LED brightness | Writes a new duty setting whenever it wants the brightness to change |
| Zen Link ALU | Computes an 8-bit result and flags | Supplies operands and an opcode, then reads the result |

Use a **bitstream** when you mean the FPGA configuration file. Use **MicroPython firmware** for the interpreter installed on the RP2350B, and **MicroPython script** for code that interpreter runs. The native `fpga.mpy` module adds Zen Link access to the interpreter; copying it does not load an FPGA bitstream.

**Try it:** [Run the LED/button demo](getting_started.md) and watch a design run after the configuration script has finished.
