# Zen documentation source

Follow the [first design tutorial](getting_started.md) to load a prebuilt image using MicroPython, Arduino, or the Raspberry Pi Pico SDK. Continue by [building and modifying a design](generating_your_first_bitstream.md) and [controlling the FPGA over Zen Link](micropython_and_zen_link.md). Browse [examples by difficulty](examples.md) for a project, or use [Troubleshooting](troubleshooting.md) to find the first failing checkpoint.

Use [Example compatibility](example_compatibility.md) to check device targets and test coverage. If you need to change or restore firmware, start with [Board recovery](board_recovery.md), then follow the [hardware verification checklist](board_validation.md).

Once the prebuilt designs work, [build your own Zen Link peripheral](custom_zen_link.md): define an accumulator, simulate its register interface, then read the result from your MCU.

## Build locally

Use Python 3.11 or newer. From the repository root, in an activated virtual environment:

```bash
python -m pip install -r docs/requirements.txt
sphinx-build -W --keep-going -b html docs/ build/
```

Open `build/index.html`. The docs build does not require Efinity, Icarus Verilog, or a connected board.

## Maintain and publish

Write user-facing guides as MyST Markdown and add them to the appropriate group in `index.rst`. For a tutorial, identify the target board, state where commands run, show the expected result at each checkpoint, and link to the next task. Reuse board images from `assets/`. When a guide points to a source file outside `docs/`, link to the Zen repository so it also works on the published site. Run `sphinx-build -W -b linkcheck docs/ build/linkcheck/` when changing external links.

[The GitHub Actions workflow](../.github/workflows/docs.yml) follows Shrike's publishing flow: a push to `main` that changes `docs/` builds the HTML and publishes `build/` to the `gh-pages` branch. After the first successful run creates that branch, select **Settings → Pages → Deploy from a branch → gh-pages → / (root)** and save. Changes only under `assets/` do not trigger this workflow.
