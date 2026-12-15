# Set up your tools

Install only the tools needed for your next step. You can run a prebuilt design before installing the FPGA toolchain.

| Task | Tools |
| --- | --- |
| Load a prebuilt bitstream | Choose MicroPython with `mpremote`, Arduino IDE with Arduino-Pico, or the Raspberry Pi Pico SDK with CMake |
| Build an FPGA project from source | Efinix Efinity 2026.1 or newer with Trion device support |
| Simulate RTL | Icarus Verilog (`iverilog` and `vvp`); some tests also need cocotb 2.x or Python packages listed by the example |
| Rebuild `fpga.mpy` | The MicroPython source matching your RP2350 firmware, GNU Make, and an Arm bare-metal GCC toolchain |

## Set up the RP2350B toolchain

Pick one path. All three run on the same RP2350B; Efinity still builds the FPGA design separately.

::::{tab-set}
:::{tab-item} MicroPython
:sync: micropython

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

Print `print("Zen connected")` at `>>>` to verify the interpreter. Press `Ctrl+X` to return to the terminal.
:::

:::{tab-item} Arduino IDE
:sync: arduino

1. Install [Arduino IDE 2](https://www.arduino.cc/en/software/). In **Preferences → Additional Boards Manager URLs**, add this Arduino-Pico package index:

   ```text
   https://github.com/earlephilhower/arduino-pico/releases/download/global/package_rp2040_index.json
   ```

2. In **Boards Manager**, install **Raspberry Pi Pico/RP2040/RP2350** by Earle F. Philhower. See the [Arduino-Pico installation guide](https://arduino-pico.readthedocs.io/en/latest/install.html).
3. Select **Generic RP2350**. Under **Tools**, select **Chip Variant → RP2350B**, **CPU Architecture → ARM**, and leave USB enabled (the default **Pico SDK** USB stack works). Use a no-filesystem flash layout that fits your board. **2 MB (no FS)** is sufficient for the demo if the RP2350B has at least 2 MiB of flash.

   ```{image} ../assets/docs/arduino-rp2350b-settings.png
   :alt: Arduino IDE Tools menu with Generic RP2350, ARM, and RP2350B highlighted
   :width: 380px
   ```

4. Install Python 3 too. It stages the sketch and embeds the FPGA binary; no LittleFS uploader or Shrike library is required.

For the first upload, enter ROM BOOTSEL on the **RP2350B**. Hold its BOOTSEL control while connecting USB, following your board revision's markings. The USB drive in this mode accepts **RP2350 UF2 firmware**; it is not where you copy a bare FPGA `.bin` file.
:::

:::{tab-item} Raspberry Pi Pico SDK
:sync: pico-sdk

Install CMake (3.20+), Ninja, Python 3, and the Arm GNU embedded toolchain (`arm-none-eabi-gcc` and `arm-none-eabi-g++`, with Newlib and C++ runtime libraries). On Windows, use the toolchain environment from the [official Raspberry Pi Pico setup instructions](https://www.raspberrypi.com/documentation/microcontrollers/c_sdk.html). Check that `cmake --version`, `ninja --version`, and `arm-none-eabi-gcc --version` work in your terminal.

For a reproducible setup, clone the SDK at the version used for this tutorial. From a directory beside your Zen checkout:

```bash
git clone --branch 2.2.0 --recurse-submodules https://github.com/raspberrypi/pico-sdk.git
```

Remember the resulting directory; you will pass its path as `PICO_SDK_PATH`. The SDK's TinyUSB submodule is needed for USB logs. The first build may fetch and build `picotool` to package the UF2, so keep the host online or install a matching `picotool` in advance.

The example supplies a minimal `zen_rp2350b` SDK target with USB logging and no default UART, LED, or SPI pin assignments borrowed from another board. Its default linker window is 2 MiB, not a statement of the board's installed flash size.
:::
::::

See [Switch firmware and recover the board](board_recovery.md) for a BOOT button photo, MicroPython backup commands, and the steps for restoring the interpreter and its files.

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
