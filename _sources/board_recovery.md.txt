# Switch firmware and recover the board

Use this procedure before switching among MicroPython, Arduino, and Raspberry Pi Pico SDK. A firmware UF2 programs the **RP2350B**; the FPGA `.bin` is a different file. Keep a copy of the firmware you want to restore and any board files you need.

## Find BOOT and RP RESET

```{figure} ../assets/docs/zen-boot-reset.webp
:alt: Zen USB-C connector with RP RESET on its left and BOOT on its right
:width: 420px

Hold **BOOT** to enter the RP2350B bootloader at power-up.
```

On the revision shown, the upper-right button marked **BOOT** puts the RP2350B into BOOTSEL when held during reset or power-up. **RP RESET** is on the other side of USB-C. The two lower buttons are FPGA application inputs. On other revisions, follow the silkscreen rather than the positions in the photo.

| USB state | What to expect | What to do there |
| --- | --- | --- |
| BOOTSEL | A USB storage volume, typically `RP2350` | Copy an RP2350 Arm `.uf2` or upload the sketch using the UF2 port. |
| Running MicroPython | A serial device, such as `/dev/ttyACM0` or `COM4` | Use `mpremote` to access the REPL and copy files to the board. |
| Running Arduino or Pico SDK firmware | A serial device if USB logging is enabled | Open a serial monitor to view logs; use BOOTSEL again to change firmware if automatic upload isn't available. |

Enter BOOTSEL by unplugging USB, holding **BOOT**, reconnecting the data cable, and releasing **BOOT** when the volume appears. If the board is externally powered, keep **BOOT** held while pressing and releasing **RP RESET**, then release **BOOT**. If no volume appears, try a known USB data cable and a direct USB port.

![Windows File Explorer showing the RP2350 BOOTSEL drive and its INFO_UF2 file](../assets/docs/zen-bootsel-usb-drive.png)

## Back up MicroPython first

From a computer terminal, close other applications using the serial port and check the files on the board:

```console
python -m mpremote connect list
python -m mpremote fs ls
```

Create an empty folder called `zen-backup` on your computer. Copy each file you need, for example (only if it exists):

```console
python -m mpremote cp :main.py zen-backup/main.py
python -m mpremote cp :fpga.mpy zen-backup/fpga.mpy
python -m mpremote cp :led-btn.bin zen-backup/led-btn.bin
```

Include `boot.py`, libraries, and your other images if present. For directories, `mpremote cp -r :lib zen-backup/` copies the named directory if it exists. Confirm the files are on your computer before uploading a new MCU firmware. The BOOTSEL volume does not expose the MicroPython filesystem.

## Return to MicroPython

1. Enter BOOTSEL and copy an Arm MicroPython UF2 known to support your Zen revision. Prefer the same version you used before; native `.mpy` modules can depend on that version.
2. Wait for the drive to disconnect and the serial port to reappear. Run `python -m mpremote repl`, then `print("Zen connected")` at `>>>`. Press `Ctrl+X` to exit.
3. List the files still on the board. Restore dependencies and bitstreams first with commands such as `python -m mpremote cp zen-backup/fpga.mpy :`. Restore `main.py` last so it does not start before its dependencies are present. Keep the backup until you've tested the restored setup.
4. Repeat [Run your first design](getting_started.md). If `CDONE` or USB communication fails, see [Troubleshooting](troubleshooting.md).
