# Set up your tools

Install only the tools needed for your next step. You can run a prebuilt design before installing the FPGA toolchain.

| Task | Tools |
| --- | --- |
| Load a prebuilt bitstream and use the REPL | RP2350 MicroPython, Python 3 on your computer, and `mpremote` |
| Build an FPGA project from source | Efinix Efinity 2026.1 or newer with Trion device support |
| Simulate RTL | Icarus Verilog (`iverilog` and `vvp`); some tests also need cocotb 2.x or Python packages listed by the example |
| Rebuild `fpga.mpy` | The MicroPython source matching your RP2350 firmware, GNU Make, and an Arm bare-metal GCC toolchain |

## Run a prebuilt design: Python, mpremote, and USB

From a terminal on your computer, check `python --version` (use `python3` if needed). To keep tools separate from your system Python, you can create a virtual environment with `python -m venv .venv`, then activate it using `source .venv/bin/activate` on Linux/macOS or `.venv\Scripts\Activate.ps1` in Windows PowerShell. Install `mpremote` in the environment you plan to use:

```bash
python -m pip install mpremote
python -m mpremote connect list
```

`mpremote` runs on the computer. MicroPython runs on the board. If the RP2350B is not already running MicroPython, confirm which firmware build supports your board before replacing the existing UF2. The [MicroPython board downloads](https://micropython.org/download/) list firmware builds by target. The repository's native `fpga.mpy` is for the Arm MicroPython target, not an RP2350 RISC-V build.

If several serial devices are attached, specify the port in each command. Replace `/dev/ttyACM0` with the board's actual port (for example `COM4` on Windows):

```bash
python -m mpremote connect /dev/ttyACM0 repl
```

## Build FPGA images: Efinity

Install [Efinity](https://www.efinixinc.com/support/) with Trion support. Launch the IDE, open an example's `.xml`, and verify that its FPGA device is available. Keep the `.peri.xml` and `.sdc` files with the project: they describe board connections and timing. The [build tutorial](generating_your_first_bitstream.md) shows the full flow.

## Run hardware-free checks: Icarus and cocotb

Install Icarus Verilog and check that `iverilog -V` and `vvp -V` run. Examples with `run-sim.sh` use Bash; on Windows, a Bash environment with access to Icarus (such as WSL with the tools installed inside it) is a straightforward way to run them. Install cocotb for the Zen Link, PWM, and ALU suites:

```bash
python -m pip install 'cocotb>=2,<3'
```

The base Zen Link suite also invokes host `gcc` to compile the C driver shim. A successful simulator run needs no FPGA board or Efinity license.

(rebuild-fpga-module)=
## Rebuild the native module when the firmware changes

Use the MicroPython source that matches the firmware on your board. The Makefile targets `armv7m` and calls MicroPython's native module tools; have `make`, Python, and `arm-none-eabi-gcc` available. If rebuilding after switching MicroPython versions, use a clean working copy or clear the old `zink/mcu/build-armv7m/` intermediates and back up the existing `fpga.mpy` first. From the repository root:

```bash
make -C zink/mcu -f Makefile.txt MPY_DIR=/path/to/micropython
```

Copy the result with `python -m mpremote cp zink/mcu/fpga.mpy :`. Check that `import fpga` succeeds in a fresh REPL session. A successful import only verifies module compatibility. Load a link-enabled bitstream and run `fpga.link_ok()` to verify the connection to the FPGA.
