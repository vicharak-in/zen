# 4. Build your own Zen Link peripheral

Build an 8-bit accumulator that the RP2350B can set, increment, and read. You’ll give it an application ID, connect it to the existing Zen Link endpoint, simulate real link frames, and run the same calculation on the board. The final check is **250 + 10 → 4**: an 8-bit register holds only the low eight bits of 260.

You can complete the simulation with **Icarus Verilog and no board**. For hardware, use **Zen R4 (T4F81)**, Efinity, and one of the MCU toolchains from [Set up your tools](tools_setup_guide.md). Start with a working checkout in which you can follow [Control the FPGA over Zen Link](micropython_and_zen_link.md). The project used below is configured for R4; its bitstream is not for R8.

## 1. Decide what a write means

The built-in control registers are useful when your logic needs a **level**, such as an LED duty setting. An accumulator needs an **event**: add once every time the MCU writes, even if the MCU sends the same number twice. Use the `usr_wr` strobe on Zen Link’s application bus for that event. Addresses below `0x0100` remain reserved for the built-in bank.

| Byte address | Register | Read | Write |
| --- | --- | --- | --- |
| `0x0100` | `APP_ID` | Always `0xAC` for this tutorial | Ignored |
| `0x0101` | `VALUE` | Current accumulator value | Replace the value with this byte |
| `0x0102` | `ADD` | Always zero | Add this byte to `VALUE`, modulo 256 |

Unmapped application addresses read as zero and ignore writes. After loading the FPGA, software must write `VALUE` before using it; the design deliberately makes no promise about its power-up value. `APP_ID` can be read immediately. It distinguishes this application from PWM or ALU, which share the common Zen Link ID at `0x0000`.

## 2. Connect the peripheral to the board wrapper

Use a working copy so the base LED/button project remains available. From the repository root in Bash:

```bash
mkdir -p build/accumulator
cp -R zink/rtl build/accumulator/
cp zink/zen_link.xml zink/zen_link.peri.xml zink/zen_link.sdc zink/package_settings.xml build/accumulator/
cp docs/snippets/accumulator/accumulator.v build/accumulator/rtl/
cp docs/snippets/accumulator/tb-accumulator.v build/accumulator/
```

The new logic in `rtl/accumulator.v` is independent of the physical pins. It samples a write at the rising fabric clock edge only when both the address and strobe match. Its read mux is combinational: `rdata` is valid when Zen Link samples it, without waiting an extra clock for `usr_rd`.

```{literalinclude} snippets/accumulator/accumulator.v
:language: verilog
```

In **`build/accumulator/rtl/top.v`**, the base wrapper already declares `usr_addr`, `usr_wr`, `usr_wdata`, and `usr_rd`. Add the following immediately before the `zen_link #(` instantiation:

```verilog
wire [7:0] usr_rdata;
accumulator u_accumulator (
    .clk(clk), .addr(usr_addr), .wr(usr_wr),
    .wdata(usr_wdata), .rdata(usr_rdata)
);
```

In that existing `zen_link` instantiation, **replace** `.usr_rdata (8'd0)` with `.usr_rdata (usr_rdata)`. Leaving the zero tie-off in place is an easy mistake: the built-in ID will still pass, but every application read will return zero. Leave the physical ports, button/LED wiring, and PLL unchanged. This peripheral has no read side effects, so it does not use `usr_rd`.

## 3. Verify the entire path in simulation

From the repository root, compile the edited board top, endpoint, peripheral, and testbench:

```bash
iverilog -g2012 -s tb_accumulator -I examples/i2c-led/sim \
  -o build/accumulator/test.vvp build/accumulator/tb-accumulator.v build/accumulator/rtl/*.v
vvp build/accumulator/test.vvp
```

Expected: **`PASS: Zen Link accumulator`**. The included host model drives the same bidirectional bus the RP2350B would drive; the test does not force values into the accumulator. It checks both IDs, a write to the read-only ID, wraparound, address aliasing, and a two-byte burst that sets `40` and adds `2`. The burst works because Zen Link increments the address for each byte: `VALUE` and `ADD` are adjacent.

:::{dropdown} Read the self-checking testbench
```{literalinclude} snippets/accumulator/tb-accumulator.v
:language: verilog
```
:::

## 4. Build the R4 image in Efinity

1. Open **`build/accumulator/zen_link.xml`**, not the original under `zink/`. Keep **T4F81** and top module **`top`**. Add `rtl/accumulator.v` to the project's design files and save. Leave the testbench and host model out of synthesis.
2. In Interface Designer, run **Check Design** and **Generate Efinity Constraints**. Run synthesis, place and route, and bitstream generation. Check the 50 MHz fabric clock in the timing report. See the [first bitstream tutorial](generating_your_first_bitstream.md) for the build flow.
3. Your working directory is named `accumulator`, but the Efinity **project name** is still `zen_link`. Look for the new output at **`build/accumulator/outflow/zen_link.hex.bin`**. Use that binary in the next step.

## 5. Read back the result on the MCU

Choose the same toolchain you used for [your first design](getting_started.md). All three paths first check configuration, then the common link ID, then `APP_ID`, and finally the calculation.

::::{tab-set}
:::{tab-item} MicroPython
:sync: micropython

If the current session owns the link pins, call `fpga.deinit()` and leave the REPL. From the repository root:

```console
python -m mpremote cp build/accumulator/outflow/zen_link.hex.bin :accumulator.hex.bin
python -m mpremote cp zink/mcu/fpga.mpy :
```

Set `FILE_NAME = 'accumulator.hex.bin'` in your local `zen-loader.py`. Run `python -m mpremote run zen-loader.py`, confirm `CDONE = 1`, then open `python -m mpremote repl` and enter:

```python
import fpga
fpga.init()
assert fpga.link_ok(), 'common Zen Link ID mismatch'
assert fpga.read(0x0100) == 0xAC, 'wrong application image'
fpga.write(0x0101, 250)
fpga.write(0x0102, 10)
print(fpga.read(0x0101))  # 4
fpga.deinit()
```
:::

:::{tab-item} Arduino IDE
:sync: arduino

From the repository root, stage a private sketch containing the custom bitstream:

```bash
python bring-up/mcu/native/prepare-demo.py --board r4 --demo blink \
  --bitstream build/accumulator/outflow/zen_link.hex.bin --arduino build/accumulator/arduino
```

Open `build/accumulator/arduino/zen_fpga_demo/zen_fpga_demo.ino`. In **the generated sketch's `zen_demo.c`**, replace the whole `if (ZEN_DEMO_MODE == 0) { ... }` block with the [native readback block below](#native-accumulator). This replaces the blink-only early return after the loader has checked `CDONE`. The preparation command copies a template, so make the edit **after** staging.

Verify and upload using **Generic RP2350 → RP2350B → ARM**. Open USB Serial Monitor at 115200. Expect `CDONE = 1` followed by `Accumulator: 4 (expected 4)`.
:::

:::{tab-item} Raspberry Pi Pico SDK
:sync: pico-sdk

In a scratch checkout, edit `bring-up/mcu/native/zen_demo.c`: replace the whole `if (ZEN_DEMO_MODE == 0) { ... }` block with the [native readback block below](#native-accumulator). Keep the `configure_fpga()` call and `CDONE` check above it. From the repository root, using Bash and your SDK path:

```bash
cmake -S bring-up/mcu/native -B build/accumulator/sdk -G Ninja \
  -DPICO_SDK_PATH=/absolute/path/to/pico-sdk -DZEN_BOARD=r4 -DZEN_DEMO=blink \
  -DZEN_BITSTREAM="$PWD/build/accumulator/outflow/zen_link.hex.bin"
cmake --build build/accumulator/sdk
```

Copy **`build/accumulator/sdk/zen_fpga_demo.uf2`** to the RP2350B BOOTSEL drive. Open the runtime USB serial port at 115200. Expect `CDONE = 1` followed by `Accumulator: 4 (expected 4)`.
:::
::::

(native-accumulator)=
### Native readback block (Arduino and Pico SDK)

Both native paths already compile `bus.c` and supply the `log_line` callback and `line` buffer in `zen_demo_run()`. The `blink` option selects configuration-only mode; this replacement adds the accumulator check before returning. The startup banner will still say `R4 / blink`, so use the application ID as your proof of which FPGA image was loaded.

```c
if (ZEN_DEMO_MODE == 0) {
    sleep_ms(5);
    bus_set_delay(16);
    bus_attach();
    if (!bus_link_ok()) {
        log_line("Common Zen Link ID mismatch");
    } else if (bus_read(0x0100) != 0xAC) {
        log_line("Wrong application image");
    } else {
        bus_write(0x0101, 250);
        bus_write(0x0102, 10);
        snprintf(line, sizeof(line), "Accumulator: %u (expected 4)",
                 (unsigned)bus_read(0x0101));
        log_line(line);
    }
    bus_detach();
    return;
}
```

## If the result is unexpected

| Observation | First thing to check |
| --- | --- |
| `Unknown module type: accumulator` | Include `rtl/accumulator.v` in the build that reported the error. The Icarus source list and Efinity project file list are independent. |
| `CDONE = 1`, common ID passes, application ID fails | Confirm the MCU loaded the newest custom binary, then check the `.usr_rdata` connection in the copied top. |
| `APP_ID` is correct, but the sum is wrong | Write `VALUE`, read it back before adding, and check that `ADD` fires only on `usr_wr`. A read should never change `VALUE`. |

**Try one change:** add a write-only `CLEAR` at `0x0103`. Before building a new image, extend the simulation to show that writing `CLEAR` sets the value to zero and reading `CLEAR` leaves the value unchanged. Use the [Zen Link reference](zen_link.md) when adding more registers.
