# Zen Link architecture and protocol

Use this page when designing a register map, choosing a pulse delay, or debugging a transaction. For a hands-on example first, see [Control the FPGA over Zen Link](micropython_and_zen_link.md) and choose your MCU toolchain.

## From a register write to FPGA logic

The MCU driver sends an address and data over the ten physical wires. Inside the FPGA, `zl_slave` samples those wires using the fabric clock and decodes the transaction. The `zen_link` wrapper routes addresses below `0x0100` to `zl_regs`, which exposes the control and status bytes as `ctrl_flat` and `stat_flat`. Higher addresses go to the `usr_*` signals for your application logic. On a read, the selected byte returns over the same eight data lines.

For the physical connections, see [Zen pinouts](pinouts.md). For an example of the application bus, see [Build your own Zen Link peripheral](custom_zen_link.md).

## What goes on the wires

Zen Link (`zink/`) is a half-duplex parallel register bus. The MCU controls `CLK` and `CS_N`; ownership of the eight data lines changes during a read. `CS_N` is active low, and `CLK` idles low. See [Zen pinouts](pinouts.md) for wiring.

| Phase | What happens |
| --- | --- |
| Header | MCU lowers `CS_N` and drives command, address high byte, and address low byte on successive clocks. Command bit 7 selects read (`1`) or write (`0`); bits 6:0 encode the byte count minus one. |
| Write data | MCU drives 1–128 data bytes. The FPGA consumes one byte per rising edge and advances the address per byte. |
| Read turnaround and data | MCU releases the bus for one turnaround clock. The FPGA then presents each response byte after a falling edge; the MCU samples just before the next rising edge. |
| End | MCU raises `CS_N`. If it ends a write early, bytes already received stay written. A frame is not an atomic transaction. |

For example, a one-byte write of `0x80` to `0x0010` sends `00 00 10 80`. A two-byte read from `0x0000` sends `81 00 00`, then uses the turnaround clock and reads `5A A5`. The data bus is byte-wide, so those are byte values, not serial bit sequences.

## Register map

| Address | Register | Access |
| --- | --- | --- |
| `0x00` | Link ID (`0x5A`) | Read |
| `0x01` | Inverted link ID (`0xA5`) | Read |
| `0x02` | Scratch | Read/write |
| `0x03` | Protocol version (`0x01`) | Read |
| `0x10`–`0x1F` | Control bytes (`ctrl_flat`); configured count only | Read/write |
| `0x20`–`0x2F` | Status bytes (`stat_flat`); configured count only | Read |
| `0x0100`–`0xFFFF` | Application-defined user bus | Design-specific |

The default design provides four control and four status registers. In Verilog, byte `k` is exposed as `[8*k +: 8]` on the corresponding flat bus. Unmapped addresses in the built-in bank (`0x0000`–`0x00FF`) read as zero and ignore writes. A valid link ID indicates link compatibility, not a particular application or error-free delivery of every transfer. The wire protocol has no CRC or acknowledgment field.

## MicroPython API

Load the FPGA before calling transport functions. The driver can claim the pins on first access even without an explicit `fpga.init()`. Use the lifecycle calls explicitly to make startup and reconfiguration clear.

| Call | Contract |
| --- | --- |
| `init()` / `deinit()` | Attach the link or release its data lines. Stop transfers and detach before reusing the configuration pins. |
| `ready()` / `link_ok()` | Read the configuration pin or test the link ID pair, respectively. Neither identifies the application. |
| `write(addr, value)` / `read(addr)` | Transfer one byte at a 16-bit address. Writes accept values `0`–`255`; reads return integers in that range. |
| `write_block(addr, buf)` / `read_block(addr, buf)` | Transfer consecutive bytes. Reads fill a writable buffer such as `bytearray`. Empty and out-of-range transfers are rejected; long transfers are split into separate frames. |
| `set_pulse_delay(loops)` / `get_pulse_delay()` | Set or retrieve the software delay in loop iterations, not nanoseconds. |

```python
import fpga

fpga.init()
assert fpga.link_ok()
fpga.write(0x02, 0x42)
assert fpga.read(0x02) == 0x42

ids = bytearray(2)
fpga.read_block(0x00, ids)
assert ids == b"\x5a\xa5"
```

## Timing and clock domains

The FPGA synchronizes and samples the asynchronous link inputs in its fabric clock domain. The host's link clock is an input signal to detect, not a second fabric clock for the link state machine. Follow these timing margins when bringing up a new design:

- Allow at least **6.5 fabric clock cycles per link half-period**: 130 ns at 50 MHz or 260 ns at 25 MHz.
- Allow `CS_N` to stay high for at least 1.5 half-periods between frames. The supplied driver already inserts a gap.
- Increase the pulse delay when the link fabric clock decreases or the RP2350B clock increases. The actual duration depends on the MCU clock and driver overhead, so do not interpret the delay setting as time. Verify the chosen setting with repeated transfers or the repo's `zink/sim/stress.py` on the board.
- If your application uses a different clock from the link endpoint, handle that crossing explicitly in your design.

See the [full protocol specification](https://github.com/vicharak-in/zen/blob/dev/zink/docs/PROTOCOL.md) for timing measurements. To run the reference co-simulation, install cocotb 2.x, Icarus Verilog, and host GCC, then run `python zink/sim/run_sim.py` from the repository root.
