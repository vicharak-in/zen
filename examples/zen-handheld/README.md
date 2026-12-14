# Zen Handheld

Run FPGA games on a Zen R4 and draw them on an SPI TFT attached to the RP2350B. The FPGA handles the two onboard buttons and game logic. The RP2350B selects and loads bitstreams, reads game state over Zen Link, and renders to the screen. USB is used for deployment and logs; a PC display app is not required.

## Hardware and wiring

![Zen board connected to an SPI TFT showing the handheld launcher menu](../../assets/docs/zen-handheld-tft.webp)

Use **Zen R4 (Trion T4F81)** with Arm MicroPython, a compatible `fpga.mpy`, a USB data cable, and a 240 × 320 SPI ILI9341 TFT module suitable for 3.3 V power and signals. Confirm the header locations for your board before wiring. The checked-in `mcu/spi_display.py` uses these **RP2350B GPIO numbers**, not FPGA pad names:

| TFT pin | Connection |
| --- | --- |
| `SCK` / `CLK` | GPIO 18 |
| `MOSI` / `SDI` | GPIO 19 |
| `DC` | GPIO 20 |
| `CS` | GPIO 17 |
| `RST` | 3.3 V by default (`PIN_RST = None`); for software reset, wire a GPIO and set `PIN_RST` to match |
| `VCC`, `GND` | 3.3 V and common ground |
| `BL` / `LED` | Follow the module's backlight wiring requirements; the example does not drive it by default |

Leave MISO and touch pins disconnected for the basic demo. Keep the cable short, and lower `BAUD` in `mcu/spi_display.py` if the picture is corrupted. Power off before changing wiring.

## Deploy the prebuilt images

1. Install `mpremote` with `python -m pip install mpremote`. List ports with `python -m mpremote connect list` and close any existing serial monitor.
2. Back up any existing `main.py` before deploying. For example, replace `COM8` with your port and run `python -m mpremote connect COM8 cp :main.py zen-main-backup.py` if that file exists. The [board recovery guide](../../docs/board_recovery.md) explains how to back up other files too.
3. In PowerShell, from `examples/zen-handheld`, run:

   ```powershell
   .\deploy.ps1 -Port COM8 -FpgaMpy ..\..\zink\mcu\fpga.mpy
   ```

   Deployment installs `mcu/boot_main_b.py` as `main.py`, copies the display and game modules, renames the bitstreams on the board as shown below, and resets the RP2350B. If the script reports a missing file or serial error, correct it and rerun before testing.

| Included file in `bitstream/` | Name on the board |
| --- | --- |
| `gb_menu.hex.bin` | `menu.hex.bin` |
| `tetris_fpga.hex.bin` | `tetris.hex.bin` |
| `runner_fpga.hex.bin` | `runner.hex.bin` |
| `chess_fpga.hex.bin` | `chess.hex.bin` |
| `flight_fpga.hex.bin` | `flight.hex.bin` |

On startup the TFT should show the launcher menu. In the menu, **A (FPGA `btn2`)** moves through the list, and **B (`btn1`)** opens the selected game or app. Hold both for about two seconds in a game or app to return to the menu. The camera app requires extra hardware; it is not needed for the TFT game demos.

## Rebuild and diagnose

- Open the corresponding `.xml` under `fpga/` in Efinity and build for the T4F81. For Windows PowerShell, `compile_all.ps1` runs the five projects with the Efinity install path set at the top of the script. Copy a freshly built `outflow/*.hex.bin` into `bitstream/` under the expected filename before redeploying.
- If a game does not load, open the runtime serial port and compare the filename and `CDONE`, link, and game-ID values with the ones the loader expects. A valid Zen Link signature alone does not identify the game. If the TFT stays blank, check power, backlight, `DC`, `CS`, and reset wiring first.
- The Runner and Tetris randomized regression scripts reference Python models (`runner_game` and `tetris_game`) that are absent from this checkout. The prebuilt deployment does not require those models. Chess has a standalone computer-turn test, but the move-generator regression needs additional vectors. See [Example compatibility](../../docs/example_compatibility.md) for the scope of available verification.
