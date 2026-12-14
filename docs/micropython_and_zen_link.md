# 3. Control the FPGA over Zen Link

**Goal:** write a value to FPGA hardware, read it back, then send operands to an FPGA arithmetic circuit and check the result. This tutorial uses the checked-in **Zen R4** images. It follows [Run your first design](getting_started.md) and does not require Efinity.

## From a register write to an LED

The RP2350B sends values to the FPGA, which stores them in control registers. The PWM circuit uses register `0x10` as its duty setting. The microcontroller does not refresh the LED: the FPGA generates the waveform continuously. All three paths below use the same register map and check the same results.

::::{tab-set}
:::{tab-item} MicroPython
:sync: micropython

Your Python calls go through `fpga.mpy`, which handles the Zen Link transaction for you.

### Load the PWM design

From the repository root, copy the driver and the R4 example image:

```console
python -m mpremote cp zink/mcu/fpga.mpy :
python -m mpremote cp examples/zink-pwm/bitstream/zink-pwm.hex.bin :
```

Set `FILE_NAME = 'zink-pwm.hex.bin'` in your local `zen-loader.py`. Run `python -m mpremote run zen-loader.py` and check for `CDONE = 1`. If your session already uses `fpga`, call `fpga.deinit()` before running the loader; several GPIOs are shared between configuration and Zen Link.

### Check the link, then set brightness

Run `python -m mpremote repl`. At `>>>`, enter:

```python
import fpga

fpga.init()
assert fpga.link_ok(), "Zen Link did not return its ID bytes"
fpga.write(0x10, 128)
fpga.write(0x11, 30)
print(fpga.read(0x10), fpga.read(0x11))  # 128 30
```

| Address | What the PWM design does with the byte |
| --- | --- |
| `0x10` | Sets LED 1 duty. |
| `0x11` | Sets LED 2 duty. |

`128` means the output is active for 128 of every 256 clock cycles; `30` means it is active for 30. The LEDs should appear at different brightness levels. Try `fpga.write(0x10, 0)` to turn LED 1 off, or `fpga.write_block(0x10, bytes([64, 192]))` to set both from one buffer. A block write walks consecutive addresses; it is not an atomic update.

## Replace the circuit: read a result from the ALU

At the prompt, call `fpga.deinit()` and press `Ctrl+X`. From your computer terminal, copy the ALU image:

```console
python -m mpremote cp examples/zink-alu/bitstream/zink-alu.hex.bin :
```

Set `FILE_NAME = 'zink-alu.hex.bin'` and run the loader again. You can reuse the same driver. Open the REPL, then enter:

```python
import fpga

fpga.init()
assert fpga.link_ok()
fpga.write_block(0x10, bytes([200, 100, 0]))  # A, B, ADD opcode
reply = bytearray(2)
fpga.read_block(0x20, reply)                 # result, flags
print(reply[0], bool(reply[1] & 0x02))       # 44 True
```

The result is `44` because the 8-bit result wraps at 256 (`300 - 256`). Bit 1 in the flags byte is the carry bit. The addresses `0x10` and `0x11` now hold operands instead of brightness: **the loaded FPGA design defines what application registers mean**. `link_ok()` checks a common Zen Link signature, so a passing check cannot distinguish PWM from ALU.
:::

:::{tab-item} Arduino IDE
:sync: arduino

### Set LED brightness and verify it

After completing the Arduino path in [Run your first design](getting_started.md), stage the R4 PWM sketch in a separate generated folder:

```bash
python bring-up/mcu/native/prepare-demo.py --board r4 --demo pwm --arduino bring-up/mcu/native/build/arduino-pwm
```

Open `bring-up/mcu/native/build/arduino-pwm/zen_fpga_demo/zen_fpga_demo.ino`. Keep **Generic RP2350**, **RP2350B**, and **ARM** selected, then upload and open the Serial Monitor. Check `CDONE = 1` and `PWM readback: 128 30`. LED 1 should appear brighter than LED 2. To try other levels, edit `levels[]` in the generated sketch's `zen_demo.c` and upload again; staging the sketch again replaces local edits to these generated copies.

### Run the ALU instead

Run the same staging command with `--demo alu` and use `bring-up/mcu/native/build/arduino-alu` as the output parent. Open the new sketch, upload, and check `ALU result: 44, carry: 1`. The MCU writes operands `200`, `100`, and the ADD opcode; the FPGA wraps the sum to eight bits and sets carry.
:::

:::{tab-item} Raspberry Pi Pico SDK
:sync: pico-sdk

### Build and load the PWM firmware

Follow the [Pico SDK setup](tools_setup_guide.md). From the repository root (adjust `PICO_SDK_PATH`):

```bash
cmake -S bring-up/mcu/native -B bring-up/mcu/native/build/r4-pwm -G Ninja -DPICO_SDK_PATH=/absolute/path/to/pico-sdk -DZEN_BOARD=r4 -DZEN_DEMO=pwm
cmake --build bring-up/mcu/native/build/r4-pwm
```

Copy `bring-up/mcu/native/build/r4-pwm/zen_fpga_demo.uf2` to the RP2350B's BOOTSEL drive. Open the USB serial port to see `CDONE = 1` and `PWM readback: 128 30`. The `main.c` entry point starts USB logging, and `zen_demo.c` configures the FPGA and uses the existing C link driver to write and read the two control bytes.

### Build and load the ALU firmware

Repeat the commands with build directory `bring-up/mcu/native/build/r4-alu` and `-DZEN_DEMO=alu`. Upload that directory's UF2 and check `ALU result: 44, carry: 1`. The read is a two-byte burst at `0x20`: result first, flags second. Bit 1 indicates carry.
:::
::::

## What carries across toolchains

Check configuration first (`CDONE`), then the common link ID, then the application result. PWM and ALU return the same common ID, but the registers at `0x10` and `0x11` change meaning when the bitstream changes. The C and MicroPython examples share `zink/mcu/bus.c`, so transport behavior and register addresses don't need to be reimplemented for each toolchain.

**Next:** [Build your own Zen Link peripheral](custom_zen_link.md) to implement and test a register map from scratch. Keep the [register and API reference](zen_link.md) handy as you work.
