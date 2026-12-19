# 1. Run your first design

**Goal:** connect to the RP2350B over USB, load an FPGA image, and confirm that the FPGA responds to the onboard buttons. This walkthrough uses a prebuilt design for **Zen R4 or R8**. You need a USB data cable, the Zen checkout, and [one RP2350B toolchain](tools_setup_guide.md). No external wiring or Efinity is needed.

## Choose the image for your board

Check the product label, board marking, or purchase record before choosing a file. Both boards use the same microcontroller, so the name of the USB serial port does not tell you which FPGA you have.

| Board | FPGA | File in `examples/led-btn/bitstream/` |
| --- | --- | --- |
| Zen R4 | Efinix Trion T4F81 | `led-btn-R4.bin` |
| Zen R8 | Efinix Trion T8F81 | `led-btn-R8.bin` |

## Load the image with your toolchain

Run the commands in a **terminal on your computer**, from the Zen repository root. If your Python 3 command is `python3`, substitute it for `python`.

::::{tab-set}
:::{tab-item} MicroPython
:sync: micropython

### Connect over USB

```console
python -m pip install mpremote
python -m mpremote connect list
python -m mpremote repl
```

Press Enter if the prompt does not appear immediately. At the **board's** `>>>` prompt, enter `print("Zen connected")`. If it prints `Zen connected`, Python code is running on the RP2350B and your USB connection works. Press `Ctrl+X` to return to the computer terminal. If you have several devices attached, [select the port explicitly](tools_setup_guide.md).

### Copy the bitstream to the RP2350B filesystem

For **R4**, run:

```console
python -m mpremote cp examples/led-btn/bitstream/led-btn-R4.bin :led-btn.bin
```

For **R8**, run this instead:

```console
python -m mpremote cp examples/led-btn/bitstream/led-btn-R8.bin :led-btn.bin
```

The colon identifies the RP2350B filesystem. Both commands store the selected file on the board as `led-btn.bin`, which lets you use the same loader instructions on either board. Run `python -m mpremote fs ls` and confirm the file is listed. This proves the copy worked; the FPGA has not yet loaded the file.

(run-bitstream)=
### Run the configuration loader

With the [Zen RP2350B firmware](tools_setup_guide.md), the loader is built in. At the REPL, `import zen` then call `zen.flash('led-btn.bin')` for PCB R0.2 or `zen.flash('led-btn.bin', revision='R0.1')` for PCB R0.1. The return value is the number of payload bytes sent after `CDONE` rises. To reuse the loader in the following tutorials, save this as `zen-loader.py` on your computer:

```python
import zen
FILE_NAME = 'led-btn.bin'
sent = zen.flash(FILE_NAME, revision='R0.2')  # change to R0.1 for that PCB
print('sent', sent, 'bytes, CDONE = 1')
```

Then run the local script **on the RP2350B** using `mpremote`:

```console
python -m mpremote run zen-loader.py
```

The script pulses the FPGA's configuration reset, streams the selected file over passive SPI, and prints the byte count and the state of `CDONE`. Look for **`CDONE = 1`**. It is a configuration status signal, so verify the actual design in the next step. `mpremote run` does not install the script as the board's `main.py`.

![Example terminal log reporting that the LED/button image loaded with CDONE high](../assets/docs/zen-fpga-load-success.png)

The capture uses a different loader. With `zen-loader.py`, look for the same configuration result rather than an exact match to the command or byte count shown.
:::

:::{tab-item} Arduino IDE
:sync: arduino

### Prepare, compile, and upload the sketch

Use the [Arduino setup](tools_setup_guide.md) first. This command stages a sketch containing the FPGA image plus the code that loads it at startup. Replace `r4` with `r8` if needed:

```bash
python bring-up/mcu/native/prepare-demo.py --board r4 --demo blink --arduino bring-up/mcu/native/build/arduino
```

1. Open `bring-up/mcu/native/build/arduino/zen_fpga_demo/zen_fpga_demo.ino` in Arduino IDE. Check **Generic RP2350 → RP2350B → ARM** under **Tools**.
2. Click **Verify** to compile. Enter the board's RP2350B BOOTSEL mode, select the UF2 board port, and click **Upload**.
3. Select the normal serial port after the reboot and open **Serial Monitor** at 115200. The sketch waits up to 10 seconds for a monitor, then loads the FPGA once. If you miss the output, reset or power-cycle and reconnect the monitor promptly.

Look for the selected board and demo name, the number of bytes sent, and **`CDONE = 1`**. The FPGA binary is embedded in the sketch, so it does not need a separate filesystem upload.
:::

:::{tab-item} Raspberry Pi Pico SDK
:sync: pico-sdk

### Build and copy a firmware UF2

After [installing the SDK](tools_setup_guide.md), replace `/absolute/path/to/pico-sdk` with your SDK path. For R8, change `r4` to `r8` in both the build directory and `ZEN_BOARD`:

```bash
cmake -S bring-up/mcu/native -B bring-up/mcu/native/build/r4-blink -G Ninja -DPICO_SDK_PATH=/absolute/path/to/pico-sdk -DZEN_BOARD=r4 -DZEN_DEMO=blink
cmake --build bring-up/mcu/native/build/r4-blink
```

1. Put the RP2350B in BOOTSEL mode and copy `bring-up/mcu/native/build/r4-blink/zen_fpga_demo.uf2` onto its USB drive. The drive disconnects when the firmware boots.
2. Open the board's **new USB serial port** in a terminal or serial monitor at 115200. Native firmware prints logs; it does not open a MicroPython REPL. It waits up to 10 seconds for the serial connection before running.
3. Look for a line such as `Zen FPGA demo: R4 / blink`, followed by **`CDONE = 1`**. CMake embedded the image in the UF2 payload, so no second upload is needed.
:::
::::

## Verify the design on the board

The two FPGA-controlled LEDs should blink together. Press one onboard button to advance the pattern and the other to toggle the speed. The button response confirms that the FPGA is running this design. The RP2350B is not drawing the pattern or polling the buttons.

```{figure} ../assets/docs/zen-led-button-demo.webp
:alt: Application buttons R-15 and R-16 above the FPGA LEDs labeled L-13 and L-14
:width: 420px

Watch **L-13** and **L-14** for the changing pattern. **PWR** and **DONE** are separate indicators.
```

If you see the expected pattern, you have verified three different things: USB and MicroPython worked, the bitstream reached the board filesystem, and the FPGA ran the expected logic. If any checkpoint failed, go directly to the matching step in [Troubleshooting](troubleshooting.md).

## Repeat after power-up, or install the loader

The FPGA configuration is volatile. With the Arduino or Pico SDK demo, the RP2350B firmware reloads its embedded image on each boot. With MicroPython, the bitstream stays on the RP2350B filesystem; rerun `python -m mpremote run zen-loader.py` after power-up or install it as a startup script.

If you want the RP2350B to configure the FPGA automatically at startup, first check `python -m mpremote fs ls`. If a `main.py` exists, back it up with `python -m mpremote cp :main.py zen-main-backup.py`. Then install your working loader with `python -m mpremote cp zen-loader.py :main.py`. Power-cycle and confirm the LEDs return to the expected pattern.

**Next:** [Build and modify the blinker for R4](generating_your_first_bitstream.md) or [control an R4 design over Zen Link](micropython_and_zen_link.md). For other projects, browse the [examples by difficulty](examples.md).
