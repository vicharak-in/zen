# 2. Build and modify an FPGA design

**Goal:** take the R4 LED blinker from Verilog to a working FPGA image, then change the rate and prove that your edit reached the board. Complete [the first design tutorial](getting_started.md) first so USB and bitstream loading are already known to work. This checked-in project targets **Zen R4 (T4F81)**; on R8 you can still run the simulation to learn the design, but you need a verified T8F81 project, pin assignments, and timing constraints before producing an R8 image.

## 1. Understand the project files

Open `examples/led-blink/` in the repository. Each layer answers a different question:

| File | What it tells you |
| --- | --- |
| `led-blink.xml` | Which FPGA to build for, which Verilog files to compile, and which module is the top level. |
| `led-blink.peri.xml` | Which physical pins and PLL resources Efinity should use. |
| `sdc/led-blink.sdc` | How fast the fabric clock is expected to run. |
| `rtl/led-blink.v` | The reusable circuit: count clock edges, toggle the LED state, then start counting from zero again. |
| `rtl/led-blink-zen4-top.v` | The board wrapper: pick the counter threshold and invert the LED signal, because a low FPGA output lights this LED. |
| `sim/tb-led-blink.v` | The logic check: use a small threshold so the test can see toggles quickly. |

At 50 MHz, a clock cycle lasts 20 ns. The board wrapper supplies `HALF_CLKS = 50_000_000`. The core counts from zero through that value, inclusive, so the output toggles approximately once per second and completes a full on/off cycle in approximately two seconds.

## 2. Simulate before building

Install Icarus Verilog as described in [Set up your tools](tools_setup_guide.md). Then run from the repository root:

```bash
bash examples/led-blink/sim/run-sim.sh
```

Look for `ALL PASS`. The test checks the counter and toggles without waiting a second of simulated time per transition. It does not verify the installed board clock, LED pin, or post-route timing.

## 3. Compile a baseline image

1. Open `examples/led-blink/led-blink.xml` in Efinity. Confirm **Trion T4F81** and top module `led_blink_zen4_top`.

   ```{image} ../assets/docs/efinity-device-and-top.png
   :alt: Efinity project dashboard with the LED Blink top module and T4F81 device properties
   :width: 350px
   ```

2. In **Interface Designer**, run **Check Design** and **Generate Efinity Constraints**. The project connects the 50 MHz oscillator through the PLL to the top-level `clk` and routes `led1` to the onboard LED.

   ![Interface Designer showing the LED Blink clock and pad configuration](../assets/docs/efinity-interface-designer.png)

   ![Close-up: Check Design and Generate Efinity Constraints are adjacent toolbar buttons](../assets/docs/efinity-interface-designer-closeup.png)

3. Run **Synthesis → Place & Route → Bitstream**. Synthesis translates RTL into primitives; place and route assigns and connects physical FPGA resources. Check the timing report before loading the result. If the flow stops with a missing LPF file, regenerate the Interface Designer constraints and try again.
4. Check the timestamp of `examples/led-blink/outflow/led-blink.hex.bin`. Use this newly generated binary, rather than the copy under `bitstream/`, to test what you just built.

## 4. Load and compare

::::{tab-set}
:::{tab-item} MicroPython
:sync: micropython

```console
python -m mpremote cp examples/led-blink/outflow/led-blink.hex.bin :led-blink-built.hex.bin
```

In your local `zen-loader.py` from {ref}`run-bitstream`, set `FILE_NAME = 'led-blink-built.hex.bin'`, then run `python -m mpremote run zen-loader.py`. You should see `CDONE = 1` followed by LED 1 toggling roughly once per second. The LED/button patterns from the first tutorial are no longer running; this image only drives the blinker.
:::

:::{tab-item} Arduino IDE
:sync: arduino

```bash
python bring-up/mcu/native/prepare-demo.py --board r4 --demo blink --bitstream examples/led-blink/outflow/led-blink.hex.bin --arduino bring-up/mcu/native/build/arduino-blink
```

Open `bring-up/mcu/native/build/arduino-blink/zen_fpga_demo/zen_fpga_demo.ino` and upload as in [Run your first design](getting_started.md). Verify `CDONE = 1` and LED 1 toggling roughly once per second. Rerun the preparation command and upload again after rebuilding the FPGA image; rebuilding it alone doesn't update the embedded bytes in the MCU firmware.
:::

:::{tab-item} Raspberry Pi Pico SDK
:sync: pico-sdk

Use an absolute path for the Efinity output in `ZEN_BITSTREAM` (the example below uses bash syntax from the repo root):

```bash
cmake -S bring-up/mcu/native -B bring-up/mcu/native/build/r4-built -G Ninja -DPICO_SDK_PATH=/absolute/path/to/pico-sdk -DZEN_BOARD=r4 -DZEN_DEMO=blink -DZEN_BITSTREAM="$PWD/examples/led-blink/outflow/led-blink.hex.bin"
cmake --build bring-up/mcu/native/build/r4-built
```

Upload `bring-up/mcu/native/build/r4-built/zen_fpga_demo.uf2`. Verify `CDONE = 1` and LED 1 toggling roughly once per second. After Efinity regenerates the binary, run the CMake build command again and copy the new UF2 to the board.
:::
::::

## 5. Change the rate and prove the new image is running

1. In `rtl/led-blink-zen4-top.v`, change the wrapper's `HALF_CLKS(50_000_000)` to `HALF_CLKS(12_500_000)`. This keeps the physical clock at 50 MHz and shortens the number of cycles between toggles by four.
2. Rerun the simulation and Efinity flow. The simulation uses its own threshold, so the hardware comparison below verifies the changed wrapper setting.
3. Repeat the load steps for your toolchain. With MicroPython, use a new board filename such as `led-blink-fast.hex.bin` and update `FILE_NAME`. With Arduino or Pico SDK, regenerate the embedded image and upload the newly built MCU firmware.
4. Expect an LED transition about every quarter second, for a full on/off cycle about every half second. If it still runs at the old rate, verify the FPGA output timestamp and which file the loader used before editing the RTL again.

**Next:** [Control an FPGA design from MicroPython](micropython_and_zen_link.md). To design your own top module, see [Designing RTL for Zen](verilog_style_guide.md).
