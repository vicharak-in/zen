# 3. Control the FPGA from MicroPython

**Goal:** write a value to FPGA hardware, read it back, then send operands to an FPGA arithmetic circuit and check the result. This tutorial uses the checked-in **Zen R4** images. It follows [Run your first design](getting_started.md) and does not require Efinity.

## From Python to an LED

The RP2350B runs your Python code. `fpga.mpy` turns a call such as `fpga.write(0x10, 128)` into a Zen Link transaction. The FPGA stores the byte at control register `0x10`, and the PWM circuit uses it as the duty setting. Python does not need to refresh the LED: the circuit keeps running at its own clock rate.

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

**Next:** look up the [register and API contract](zen_link.md), then use the [RTL guide](verilog_style_guide.md) to plan a register map for your own design.
