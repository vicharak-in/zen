# Troubleshooting by checkpoint

Work through these checks in order. A later test tells you little if an earlier layer has not passed: a listed USB port doesn't prove MicroPython responds, and a high configuration flag doesn't prove the right application is running.

| What you can observe | What it proves | Where to look next |
| --- | --- | --- |
| `>>>` and a printed message | The USB serial connection and MicroPython work. | Copy and list the image. |
| Image appears in `mpremote fs ls` | The RP2350B can see a file with that name. | Run the loader and inspect its byte count and `CDONE`. |
| `CDONE = 1` after loading | The FPGA reported configuration done. | Check the behavior you expect from this image. |
| `fpga.link_ok()` is `True` | The common Zen Link ID registers respond. | Check an application-specific status value or visible behavior. |

## USB port, firmware upload, or REPL isn't working

1. Run `python -m mpremote connect list`, unplug the board, then repeat after reconnecting it. Look for the port that appears with the board. If nothing changes, try a known USB data cable and a different port.
2. Close serial monitors and other programs that may hold the port. Use `python -m mpremote connect PORT repl`, replacing `PORT` with the actual serial device.
3. If the host detects a device but there's no MicroPython prompt, confirm the microcontroller is running a Zen-compatible RP2350 MicroPython image. If access is denied, check the host's serial port permissions. See [Set up your tools](tools_setup_guide.md).

**Arduino or Pico SDK:** The BOOTSEL drive appears during upload, and a separate USB serial port appears after the firmware boots. Open the latter to view the output. If the sketch or UF2 uploads but you see no logs, check that USB was enabled, select the new port, then reset the board and open your serial monitor within 10 seconds. Close `mpremote` or any other serial monitor before opening a second one.

See [Switch firmware and recover the board](board_recovery.md) for the BOOT button location and MicroPython backup and restore steps.

## Loader cannot open the image, or CDONE stays low

- **File error:** compare the name in `python -m mpremote fs ls` with the exact `FILE_NAME` in the script you actually ran. A name after the colon in `mpremote cp` is a destination filename on the board.
- **Wrong embedded image:** for Arduino, open the generated sketch for the selected board and demo, not the template. For Pico SDK, check `ZEN_BOARD`, `ZEN_DEMO`, and any `ZEN_BITSTREAM` override in the selected build directory. Rebuild and upload the new MCU firmware after changing the image.
- **`CDONE = 0`:** verify R4 versus R8, and use a binary file. Efinity may produce several formats; the tutorials use the binary `.hex.bin`, not textual `.hex`. Copy the file again if its byte count looks wrong. For a custom image, try the [known prebuilt LED/button demo](getting_started.md) to separate a build problem from a board or loading problem.
- **Works until power-off:** the FPGA image is volatile. Rerun the loader, or install it as the board's `main.py` as described in [the first tutorial](getting_started.md).

## Zen Link or the application doesn't respond

| Symptom | What to check |
| --- | --- |
| `ImportError` for `fpga` | Confirm `fpga.mpy` is present on the board's filesystem. |
| `incompatible .mpy` | The prebuilt module and the board firmware don't match. See {ref}`rebuild-fpga-module`. |
| `link_ok()` fails | Check that you've loaded a design with Zen Link. The standalone LED/button and LED Blink designs are intentionally not link endpoints. |
| Works at 50 MHz but fails on a slower design | Increase the link half-period; see the [timing reference](zen_link.md). Also verify the link clock pad for the target package. |
| `link_ok()` passes but a write has no visible effect | Check the image's register map and the exact loader filename. Read back a known register and confirm the design's expected output, such as PWM changing LED brightness or ALU returning a sum. |
| Applying a new bitstream fails after using `fpga` | Call `fpga.deinit()` and stop link traffic before configuring. GPIO 0–3 share the link and SPI configuration roles. |

## Efinity build or board output fails

- **Missing constraints:** run Interface Designer's **Check Design** and **Generate Efinity Constraints** before rebuilding.
- **Simulation passes, but the board output is wrong:** compare the FPGA device, top-level port names, pin assignments, active-low signals, and actual PLL output to the design's assumptions.
- **Timing isn't met:** check the clock named in the timing report, the requested period in the SDC, and the critical path. Lowering a clock or pipelining the design may change both timing constraints and application behavior. If Zen Link uses that clock, check the link pulse delay again.

When reporting a problem, include your board variant, Efinity and MicroPython versions, exact bitstream name, last successful checkpoint, and the first error or unexpected output.
