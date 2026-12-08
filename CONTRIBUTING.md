# Contributing to Zen

Thanks for your interest in contributing to **Zen**! Zen is Vicharak's next-generation FPGA + MCU development board family (**Zen R4** with Efinix Trion T4F81 + RP2350B, and **Zen R8** with Efinix Trion T8F81 + RP2350B), and every contribution—whether a new example, RTL bug fix, Zen Link improvement, or documentation update—helps grow the ecosystem.

## Ways to Contribute

- **Add an FPGA or Zen Link example** — New examples directly help learners and showcase what the Trion FPGA + RP2350B pair can do. See [Submitting an Example](#submitting-an-example) below.
- **Report a bug** — Something broken in RTL, firmware, pinouts, or bring-up scripts? \[suspicious link removed\] with your board variant (`Zen R4` or `Zen R8`), Efinity version, MicroPython version, and steps to reproduce.
- **Improve documentation** — Found unclear steps, missing pinout notes, or outdated instructions? Open a PR against `docs/`, `zink/docs/`, or an example's `README.md`.
- **Suggest a feature or example idea** — Head to \[suspicious link removed\] and post in the Ideas category.
- **Share your project** — Built something cool with Zen or a ZEP (Zen Expansion Port) Hat? Post it in \[suspicious link removed\].

## Getting Started

### Hardware

You'll need a **Zen R4** (`T4F81` + `RP2350B`) or **Zen R8** (`T8F81` + `RP2350B`) board. Both boards share the exact same PCB and pinout—only the FPGA density differs.

We also sponsor hardware from time to time; if you have a compelling project or example idea, reach out to us on Discord or GitHub Discussions.

### Software You'll Need

| Tool | What It's For | Link / Install |
| --- | --- | --- |
| Efinity IDE (2026.1+) | Synthesizing, placing & routing, and generating `.hex.bin` bitstreams for Trion T4F81 / T8F81 | [Efinix Support Center](https://www.efinixinc.com/support/) |
| MicroPython (RP2350) | Running host firmware and loading FPGA bitstreams on the RP2350B | [MicroPython Downloads](https://micropython.org/download/) |
| `mpremote` | Copying bitstreams/scripts and running REPL commands over USB | `pip install mpremote` |
| Icarus Verilog & `cocotb` 2.x | Running RTL testbenches (`sim/run-sim.sh` and `sim/run-sim.py`) | `apt install iverilog` / `pip install cocotb` |
| Git | Version control | [Download](https://git-scm.com/) |

### Fork, Branch, Build, PR

```bash
# 1. Fork the repo on GitHub, then clone your fork
git clone https://github.com/<your-username>/zen.git
cd zen

# 2. Create a kebab-case branch from dev (or main, as appropriate)
git checkout -b feat/my-new-example

# 3. Build the bitstream in Efinity, run simulation, and test on Zen hardware

# 4. Commit with a clear message (never commit Efinity outflow/ or work_*/ dirs)
git add .
git commit -m "feat: add pwm-dimmer example for Zen R4"

# 5. Push and open a Pull Request
git push origin feat/my-new-example
```

Open your Pull Request against the target branch (`dev` for active development, or `main` for release fixes).

## Submitting an Example

Examples live under `examples/` and are the heart of the repository. Every new example should follow the standard folder layout, naming rules, and hardware conventions below.

### Folder Structure

```text
examples/
└── your-example-name/
    ├── README.md                          # Required — overview, pins, build, load, expected output
    ├── your-example-name.xml              # Efinity project file (T4F81 for Zen R4, T8F81 for Zen R8)
    ├── your-example-name.peri.xml         # Efinity Interface Designer pinout & PLL setup
    ├── rtl/
    │   ├── your-example-name-zen4-top.v   # Zen R4 top-level wrapper
    │   └── your-example-name.v            # Core Verilog module(s)
    ├── sdc/
    │   └── your-example-name.sdc          # Timing constraints (clock + false paths)
    ├── sim/
    │   ├── tb-your-example-name.v         # Self-checking testbench
    │   └── run-sim.sh                     # Simulation runner (or run-sim.py for cocotb)
    ├── firmware/                          # Include only if the example uses the RP2350B
    │   ├── RP2350/
    │   │   └── your-example-name.py       # RP2350B MicroPython script
    │   └── pc-tools/                      # Optional host-side PC tools (if needed)
    └── bitstream/
        └── your-example-name.hex.bin      # Pre-built bitstream (required)
```

> **Note:** Do not commit Efinity generated folders (`outflow/`, `work_syn/`, `work_pnr/`, `work_dbg/`, `ooc/`, `ip/`) or `.lock` files.

### Naming Conventions (`kebab-case`)

Zen uses **`kebab-case`** (all lowercase, words separated by `-`) for folders, HDL files, project configs, constraints, bitstreams, and runnable scripts:

- **Example folders:** `kebab-case` (e.g., `led-blink`, `uart-sum`, `zink-pwm`, `button-debouncer`)
- **Verilog RTL & testbench files:** `kebab-case.v` (e.g., `uart-rx.v`, `led-blink-zen4-top.v`, `tb-led-blink.v`)
- **Efinity project, peripheral & SDC files:** `kebab-case` matching the folder name (`your-example-name.xml`, `your-example-name.peri.xml`, `sdc/your-example-name.sdc`)
- **Pre-built bitstreams:** `kebab-case` matching the folder name (`bitstream/your-example-name.hex.bin`)
- **Shell runners & standalone CLI scripts:** `kebab-case` (`sim/run-sim.sh`, `sim/run-sim.py`, `firmware/RP2350/your-example-name.py`)
- **Importable Python modules (exception):** `snake_case.py` (e.g., `zen_spi.py`, `zink_uart.py`, `tinyml_zink.py`, `test_zink_alu.py`). Python `import` syntax does not allow hyphens, so any `.py` file imported by another script or by `cocotb` **must** use underscores.
- **Standard repository exceptions:** `README.md`, `LICENSE.md`, `LICENSE_HW.md`, `.gitignore`, and `firmware/RP2350/`.

### Example README Template

Use this template for `examples/your-example-name/README.md`:

```markdown
# Example Name

**Difficulty:** Beginner / Intermediate / Advanced
**Uses MCU (RP2350B):** Yes / No
**Uses Zen Link (`zink`):** Yes / No
**External Hardware:** None / List external components

## Overview

2–3 sentences explaining what this example does and what you'll learn from it.

## Compatibility

| Board | FPGA | Status |
| --- | --- | --- |
| Zen R4 | Trion T4F81 | ✅ Tested |
| Zen R8 | Trion T8F81 | ⬜ Untested |

## Pinout & Hardware Setup

List the FPGA pads and RP2350B GPIOs used (or note "No external wiring required; uses onboard LEDs/buttons and Zen Link").

## Quick Start (Pre-Built Bitstream)

1. Copy `bitstream/your-example-name.hex.bin` (and `zink/mcu/fpga.mpy` if using Zen Link) to the RP2350B:
   ```bash
   python -m mpremote cp bitstream/your-example-name.hex.bin :
   ```
2. Set `FILE_NAME = 'your-example-name.hex.bin'` in `bring-up/mcu/rp_fpga_flash.py`, upload it as `main.py`, and run:
   ```bash
   python -m mpremote exec "import main"
   ```
   Confirm `CDONE = 1`.
3. (If using MCU firmware) Run the MicroPython script:
   ```bash
   python -m mpremote run firmware/RP2350/your-example-name.py
   ```

## Build From Source

### FPGA (Efinity)
1. Open `your-example-name.xml` in Efinity (device **T4F81** for Zen R4).
2. In Interface Designer, run **Check Design** and **Generate Efinity Constraints**.
3. Run the full flow (**Synthesis → Place & Route → Bitstream**).
4. Copy `outflow/your-example-name.hex.bin` into `bitstream/`.

### Simulation
```bash
cd sim
./run-sim.sh   # or: python run-sim.py
```

## How It Works

Concise technical explanation of the Verilog design, register map (if using Zen Link), and RP2350B firmware.

## Expected Output

Describe what the user should see on the onboard LEDs, terminal, or connected hardware.
```

### Pre-Built Bitstreams

Every example **must** include a pre-built `.hex.bin` bitstream in `bitstream/your-example-name.hex.bin` so users can load and run it immediately with `bring-up/mcu/rp_fpga_flash.py` without installing Efinity.

### Zen Hardware & RTL Checklist

Before opening a PR, verify these board-specific rules:

- **Clocking:** The onboard oscillator is **50 MHz** on `GPIOL_20` (`clk_pad` → `PLL_0`). Ensure your `.sdc` `create_clock` period and Verilog `CLK_FREQ` parameters match the actual PLL output frequency.
- **Onboard LEDs & buttons:** `led1` (`GPIOL_13`) and `led2` (`GPIOL_14`) are **active-low**. `btn1` (`GPIOR_15`) and `btn2` (`GPIOR_16`) are **active-low** switches to GND and must be configured as `input` with `pull_option="weak pullup"` in `.peri.xml`. Never drive button pins as outputs.
- **Zen Link (`zink`):** Prefer `zink/` (`zen_link.v`, `zl_slave.v`, `zl_regs.v`, and `fpga.mpy`) for RP2350B ↔ FPGA communication. Note that on the T4F81 package, Zen Link `CLK` (pin `J2`, RP2350 `GPIO 28`) maps to **`GPIOL_09`** in Efinity. If your fabric clock runs slower than 50 MHz (for example, 25 MHz), raise `fpga.set_pulse_delay()` in MicroPython so the link half-period stays ≥ 6.5 FPGA clocks.
- **CDC & resets:** Pass asynchronous inputs (buttons, external SPI/UART/sensor lines) through 2-FF synchronizers (3-FF for edge detection). Avoid driving asynchronous flip-flop resets (`negedge rst_n`) directly from combinational LUT logic.
- **Simulation:** Test your top-level wrapper as well as inner modules so button/LED polarity, power-on reset, and port wiring are verified.

## Submitting a Bug Fix or Improvement

1. Check [open issues](../../issues) to see if someone has already reported the problem.
2. If not, [open an issue](../../issues/new) first to align on the fix.
3. Fork, branch, fix, verify in simulation and on hardware, and submit a PR.
4. Reference the issue number in your PR description (e.g., `Fixes #42`).

## Documentation Contributions

Documentation lives in `docs/` and `zink/docs/`. Helpful contributions include:

- Clearer setup and troubleshooting guides
- Pinout and ZEP (Zen Expansion Port) documentation updates
- Wiring diagrams and photos of verified hardware setups

For changes to the Sphinx site, follow [the local build instructions](docs/README.md#build-locally) and check that it builds without warnings.

## Pull Request Guidelines

### Good PRs

- **Focused** — One example, one feature, or one bug fix per PR
- **Tested** — Verified in simulation and on actual Zen hardware (state `Zen R4` or `Zen R8` in the PR description)
- **Complete** — Includes RTL, `.xml`, `.peri.xml`, `.sdc`, `sim/`, pre-built `.hex.bin` bitstream, firmware (if applicable), and `README.md`
- **Clean** — No generated Efinity build artifacts (`outflow/`, `work_*/`, `.lock`) or `__pycache__/`

### Commit Messages

Use clear, conventional commit messages:

```text
feat: add zink-spi-dma example for Zen R4
fix: synchronize cpb divider into core_clk in zl-uart-bridge
docs: update Zen Link J2 pin mapping to GPIOL_09
refactor: standardize led-btn directory layout and naming
test: add top-level wrapper checks to button-debouncer sim
```

Prefixes: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`.

### What to Avoid

Please avoid PRs for:

- Formatting-only or whitespace-only churn
- Isolated comment typo fixes (open an issue so we can batch them)
- Unverified RTL or firmware changes that haven't been built or tested on hardware

## Code Style

### Verilog (RTL)

- **File names:** `kebab-case.v` (e.g., `spi-master.v`, `led-blink-zen4-top.v`)
- **Module and signal identifiers:** `snake_case` inside Verilog files
- One module per file, with a short header comment describing ports and behavior
- Use non-blocking assignments (`<=`) in sequential `always @(posedge clk)` blocks and blocking assignments (`=`) in combinational `always @*` blocks
- Use parameterized designs (`CLK_FREQ`, widths, depths) instead of hardcoded magic numbers

### C (RP2350 Native Modules / `zink/mcu/`)

- Compile cleanly with `-Wall -Wextra -Wpedantic`
- Use `UPPER_CASE` for `#define` register addresses, masks, and pin constants
- Use `snake_case` for functions and variables
- Document hardware register offsets against the RP2350 datasheet / `pico-sdk`

### MicroPython (`firmware/RP2350/`)

- Follow PEP 8 (`snake_case` for variables and functions)
- Use `kebab-case.py` for standalone runnable scripts and `snake_case.py` for importable modules
- Keep board pin definitions and constants grouped at the top of the file
- Release resources cleanly (`try ... finally`, `fpga.deinit()` before reloading a bitstream)

## Community

- **Discord** — [Join](https://discord.com/invite/EhQy97CQ9G) for real-time help and discussion
- **GitHub Discussions** — For longer-form questions, ideas, and show & tell
- **Twitter/X** — [@Vicharak_In](https://x.com/Vicharak_In)
- **Forum** — [discuss.vicharak.in](https://discuss.vicharak.in/)

## License

By contributing to Zen, you agree that your contributions will be licensed under the project's dual license:

- **Software** (MicroPython, C, host tools, scripts): [Apache-2.0](LICENSE.md)
- **Hardware** (HDL/RTL, schematics, PCB files, constraints): [CERN Open Hardware License v1.2](https://www.google.com/search?q=LICENSE_HW.md)

Thank you for helping build the Zen open-source FPGA ecosystem.
