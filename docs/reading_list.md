# Further reading

## For a register or timing question

- Start with the [Zen Link reference](zen_link.md) for common registers and host calls. The [wire protocol specification](https://github.com/vicharak-in/zen/blob/dev/zink/docs/PROTOCOL.md) also includes reported board speed measurements and frame timing.
- If you're adding custom logic, see [Using Zen Link with your own design](https://github.com/vicharak-in/zen/blob/dev/zink/docs/USING_ZINK.md) for wrapper code and a user-bus example.

## For a tool or device question

- [Efinix support](https://www.efinixinc.com/support/): go here for installer access, FPGA package information, and passive-SPI configuration details.
- [Raspberry Pi silicon documentation](https://www.raspberrypi.com/documentation/microcontrollers/microcontroller-chips.html): look up RP2350 GPIO, PIO, or peripheral details in the silicon manual.
- [MicroPython `mpremote` reference](https://docs.micropython.org/en/latest/reference/mpremote.html): check command arguments for serial selection, file transfer, raw REPL, and automatic soft resets.
- [cocotb documentation](https://docs.cocotb.org/en/stable/): use this when writing a Python testbench or choosing the simulator runner.

## For a contribution

See the [Zen contribution guide](https://github.com/vicharak-in/zen/blob/main/CONTRIBUTING.md) for naming, the example layout, and the hardware checklist. When something is unclear or doesn't work, include the smallest example and [last passing checkpoint](troubleshooting.md) in your issue or patch.
