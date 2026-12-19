# Designing RTL for Zen

Start with a worked example whose FPGA target and clock are close to your design. Keep the reusable circuit separate from the wrapper that connects it to Zen's pins, clocks, and register bus. This lets you test the logic without modeling the entire board, while still testing the wrapper for errors in wiring and polarity.

## 1. Write down the interface before writing the wrapper

For each pin or register, describe its direction, default state, and when it changes. The checked-in ALU is a useful starting point: the host writes two operands and an opcode, then reads a result byte and a flags byte. The ALU core itself doesn't need to know where those registers live.

For a slower, stateful accelerator, define the sequence as well as the addresses. One possible contract is: write input bytes, write a separate `START` register last, poll for `DONE` with a timeout, then read a stable result. A Zen Link burst applies writes one byte at a time. If a partial update would change the calculation, latch the entire input set on the start event rather than reading live control bytes throughout the operation.

## 2. Connect the FPGA logic to the board

- **Clocks:** match the PLL output, SDC period, and RTL frequency parameters. For a counter or serial clock divider, document what changing the fabric frequency does to real time.
- **Pin polarity:** keep internal signals meaningful (`led_on`, `button_pressed`) and handle active-low pins in the board wrapper. Standard R4 button pins are inputs with a weak pull-up.
- **Reset and startup:** document reset polarity and which state must be known before you accept a transaction or drive an output. Test the behavior immediately after reset, not only after the first command.
- **Asynchronous inputs:** synchronize asynchronous button inputs before using them; debounce if a mechanical press must count once. If you cross a multi-bit bus between fabric clocks, use a handshake or an asynchronous FIFO as appropriate. Independent bit synchronizers don't make a word coherent.

For a Zen Link endpoint, add `zink/rtl/zen_link.v`, `zl_slave.v`, and `zl_regs.v`. Connect `ctrl_flat` and `stat_flat` to your register map; match `link_d_in`, `link_d_out`, `link_d_oe`, `link_clk_in`, and `link_csn_in` to the peripheral configuration. If you use addresses above `0x00FF`, connect the `usr_*` interface and make `usr_rdata` valid when `usr_rd` is high. If you don't use that interface, tie its read data to zero. The [integration guide](https://github.com/vicharak-in/zen/blob/dev/zink/docs/USING_ZINK.md) works through the ALU wrapper in detail.

## 3. Verify the core, wrapper, and board separately

| Level | A good first check |
| --- | --- |
| Core simulation | Drive known inputs, check exact outputs, and include reset and boundary values. |
| Wrapper simulation | Check the first command after reset, output polarity, and the actual register addresses using link frames. |
| Efinity reports | Check matched ports, clock constraints, resource usage, and whether placement and routing meet timing. |
| Hardware | Load the new image under a distinct filename and check observable behavior or a design-specific version register. |

Use nonblocking assignments (`<=`) in clocked logic and blocking assignments (`=`) in combinational logic. Give combinational outputs defaults and use sized constants when widths affect the interface. For a contributed example, use `kebab-case` for file and directory names and `snake_case` for HDL identifiers. See the [contribution guide](https://github.com/vicharak-in/zen/blob/main/CONTRIBUTING.md) for project files and review expectations.
