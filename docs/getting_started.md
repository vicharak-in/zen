# 1. Run your first design

**Goal:** connect to the RP2350B over USB, load an FPGA image, and confirm that the FPGA responds to the onboard buttons. This walkthrough uses the prebuilt LED/button design for **Zen R4 or R8**. You need a USB data cable, a Zen board already running RP2350 MicroPython, and the Zen checkout. You won't need external wiring or Efinity for this step.

## Choose the image for your board

Check the product label, board marking, or purchase record before choosing a file. Both boards use the same microcontroller, so the name of the USB serial port does not tell you which FPGA you have.

| Board | FPGA | File in `examples/led-btn/bitstream/` |
| --- | --- | --- |
| Zen R4 | Efinix Trion T4F81 | `led-btn-R4.bin` |
| Zen R8 | Efinix Trion T8F81 | `led-btn-R8.bin` |

## 1. Check the USB connection

Open a **terminal on your computer**. If you don't have the example files yet, run `git clone --branch dev https://github.com/vicharak-in/zen.git`, then `cd zen`. Run the commands below from the repository root. On systems where the Python 3 command is named `python3`, use that name throughout the guides.

```console
python -m pip install mpremote
python -m mpremote connect list
python -m mpremote repl
```

Press Enter if the prompt does not appear immediately. At the **board's** `>>>` prompt, enter `print("Zen connected")`. If it prints `Zen connected`, Python code is running on the RP2350B and your USB connection works. Press `Ctrl+X` to return to the computer terminal. If you have several devices attached, [select the port explicitly](tools_setup_guide.md).

## 2. Copy the bitstream to the board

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
## 3. Run the configuration loader

Make a local copy of `bring-up/mcu/rp_fpga_flash.py` named `zen-loader.py` in the repository root. In the copy, change the `FILE_NAME` line to:

```python
FILE_NAME = 'led-btn.bin'
```

Then run the local script **on the RP2350B** using `mpremote`:

```console
python -m mpremote run zen-loader.py
```

The script pulses the FPGA's configuration reset, streams the selected file over passive SPI, and prints the byte count and the state of `CDONE`. Look for **`CDONE = 1`**. It is a configuration status signal, so verify the actual design in the next step. `mpremote run` does not install the script as the board's `main.py`.

## 4. Verify the design on the board

The two FPGA-controlled LEDs should blink together. Press one onboard button to advance the pattern and the other to toggle the speed. The button response confirms that the FPGA is running this design. The RP2350B is not drawing the pattern or polling the buttons.

If you see the expected pattern, you have verified three different things: USB and MicroPython worked, the bitstream reached the board filesystem, and the FPGA ran the expected logic. If any checkpoint failed, go directly to the matching step in [Troubleshooting](troubleshooting.md).

## Repeat after power-up, or install the loader

The bitstream file stays on the RP2350B filesystem, but the FPGA configuration is volatile. After disconnecting power, reconnect the board and rerun `python -m mpremote run zen-loader.py`.

If you want the RP2350B to configure the FPGA automatically at startup, first check `python -m mpremote fs ls`. If a `main.py` exists, back it up with `python -m mpremote cp :main.py zen-main-backup.py`. Then install your working loader with `python -m mpremote cp zen-loader.py :main.py`. Power-cycle and confirm the LEDs return to the expected pattern.

**Next:** [Build and modify the blinker for R4](generating_your_first_bitstream.md), or [use MicroPython to control an R4 design](micropython_and_zen_link.md). For other starting points, see [Choose an example](examples.md).
