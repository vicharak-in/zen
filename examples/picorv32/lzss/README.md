# LZSS on PicoRV32

The LZSS compressor as C firmware on the PicoRV32 soft CPU of [PicoRV32](..), on the Vicharak Zen R8 (Efinix Trion T8F81 + RP2350). The RP2350 sends a file to the CPU and gets the compressed bytes back over the Zen Link. The CPU system (`rtl/zen-picorv32-top.v`) bit-bangs its UART on gpio pins, and a bridge in the board top `rtl/picorv32-lzss-zen4-top.v` turns those pins into Zen Link bytes.

## Status

| Check | Result |
| --- | --- |
| Simulation (Icarus Verilog, self-checking) | passes: the real firmware on the CPU system alone over its UART pins, and the board top through real Zen Link frames (200 bytes); the output is identical to the Python reference encoder and decompresses back to the input |
| Efinity project, pad assignment, timing | built: 2,803 / 3,888 logic elements (72%), 2,548 of them LUTs/adders, and 14 / 15 memory blocks. Both clocks meet timing: `clk` (50 MHz) max 53.5 MHz, setup slack +1.29 ns; `clk_core` (25 MHz) max 29.4 MHz, setup slack +5.95 ns |
| On hardware | **works** on the Zen R4 (R0.1 board, original T4F81 build): a 2,402-byte text file compressed to 329 bytes (14.0%) in 0.4 s; the board's output is identical to the Python reference encoder and decompresses back to the input |

## Zen R8 configuration

To fit with the Zen Link, the board top builds the CPU with interrupts off (`IRQ = 0`), the two-stage shifter (`BARREL = 0`), no multiplier and no divider (`MUL = 0`, `DIV = 0`; the firmware does not use them), and the bridge uses a fixed 115200 baud rate and simple FIFO flags (`FIXED_BAUD = 1`, `LITE = 1`). `picorv32.v` is not changed. The simulation runs the firmware on exactly this configuration, so an instruction the CPU lacks would make it fail.

## Layout

- `rtl/` `picorv32-lzss-zen4-top.v` (board top: Zen Link bridge + the CPU system), `zen-picorv32-top.v` (CPU, 3 KB memory, GPIO, UART pins), `picorv32.v`, `picorv32-regs-bram.v`, `zl-uart-bridge.v`, `zl-afifo.v`, `zink/` (Zen Link: `zen-link.v`, `zl-slave.v`, `zl-regs.v`)
- `sim/` `tb-lzss-core.v` (CPU system alone over UART pins), `tb-lzss-zink.v` (through the Zen Link), `zink-host-model.vh`, `lzss-ref.py` (Python reference encoder), `lzss-in.hex` (test input), `run-sim.sh`
- `firmware/riscv/` `firmware.hex` (baked into the bitstream, a copy of `lzss/lzss.hex`) and the C source with `build.sh`: `lzss/`
- `bitstream/` `lzss.hex.bin` (built for the Zen R8)
- Efinity: `lzss.xml`, `lzss.peri.xml`, `sdc/lzss.sdc`

## Simulate

```
bash sim/run-sim.sh    # needs iverilog and python3; about 2 minutes; prints PASS twice
```

To rebuild the firmware hex (needs a RISC-V toolchain): `bash firmware/riscv/src/build.sh`, then copy `lzss.hex` to `firmware/riscv/firmware.hex`.

## Build and load

The built bitstream is in `bitstream/lzss.hex.bin`; load it with the board loader (`load-zen.ps1` of the Zen examples, or by hand):

```
python -m mpremote cp bitstream\lzss.hex.bin :
python -m mpremote exec "import main as m; m.FILE_NAME='lzss.hex.bin'; m.configure()"
```

To rebuild it, open `lzss.xml` in Efinity (top module `picorv32_lzss_zen4_top`) and run the full flow. The PLL needs two outputs: `clk` 50 MHz (divider 16) for the Zen Link and `clk_core` 25 MHz (divider 32) for the CPU. The result is `outflow/lzss.hex.bin`.

## Using it

Load the bitstream, press btn1 (resets the CPU), then run the host tool from the compengine `pc-tools` folder:

```
python lzss-host.py rp:COM8 FILE        # writes FILE.lzb, checks it against the Python encoder and decompresses it again
python rp-check.py COM8                 # optional link check: sends 00 and expects 00 back
```

The byte protocol is one block at a time: the PC sends the block length (1 to 64) and the bytes, the CPU answers with the compressed length and the compressed bytes; a length of 0 resets the history and is answered with 0. The CPU works through the file at about 6 KB/s.

Use `lzss-host.py` for this build. The `compress FILE --rp COM8` command of the compengine tools speaks the protocol of the hardware engine (`compengine/lzss-engine`) and will get no answer from the CPU; worse, the bytes it sends leave the firmware out of step with its block framing, and then every later request is answered wrongly until the bitstream is loaded again (btn1 alone does not clear it). If that happens, reload the bitstream. Those PC tools are not part of this example.

## Zen V1.0 R0.2 port (Zen R8, Trion T8F81)

This copy is retargeted for Zen **V1.0 R0.2** boards. It builds in Efinity 2026.1 for the T8F81; the bitstream is `bitstream/lzss.hex.bin` (also in `outflow/` after a build).

- FPGA configuration from the RP2350 uses the R0.2 pins: CCK = GPIO2, SS = GPIO1, CDI = GPIO3, SO = GPIO0 (CDONE = GPIO4, CRESET = GPIO5). Use the loaders in this tree (`bring-up/mcu/rp_fpga_flash.py`); the R0.1 loader leaves CDONE = 0 on an R0.2 board.
- RP2350-facing pads were moved so every signal stays on the same RP2350 GPIO (pin tables above are already updated):

  | Signal | R0.1 pad | R0.2 pad | RP2350 GPIO |
  | --- | --- | --- | --- |
  | `link_d[4]` | GPIOL_04 | GPIOL_06 | 0 |
  | `link_d[5]` | GPIOL_02 | GPIOL_01 | 1 |
  | `link_d[6]` | GPIOL_01 | GPIOL_02 | 2 |
  | `link_d[7]` | GPIOL_06 | GPIOL_04 | 3 |

- Hardware status of this port: not yet tested on an R0.2 board. Hardware results elsewhere in this README are from the original R0.1 board with the T4F81 build.
