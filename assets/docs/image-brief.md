# Zen documentation image brief

Create the assets below for the Zen developer guide. Deliver them in one folder using the **exact kebab-case filenames** listed here. The final repository location for all images is `assets/docs/`. Start with the recovery photo, pinouts, and first-example photo.

## Required images

| Filename | What to capture or draw | Where it goes |
| --- | --- | --- |
| `zen-boot-reset.webp` | Close-up of one board’s USB-C end with arrows to **BOOT**, **RP RESET**, and **USB-C**. Keep the silkscreen legible. You can crop the existing `assets/zen.jpg`. | `docs/board_recovery.md` → **Find BOOT and RP RESET** |
| `zen-r4-pinout.svg` | Top-down Zen R4 diagram labeled **T4F81** and with the PCB revision. Show USB-C orientation, connector and pin numbers, power and ground, MCU GPIO vs. FPGA pads, and verified ZEP assignments and voltage limits. | `docs/pinouts.md` → **Board headers and ZEP** |
| `zen-r8-pinout.svg` | Zen R8 version of the pinout, labeled **T8F81** and with the PCB revision. Use the same layout as the R4 diagram and verify the mapping against the R8 hardware drawings. | `docs/pinouts.md` → **Board headers and ZEP** |
| `zen-led-button-demo.webp` | Photo of a powered Zen running the prebuilt LED/Button demo. Label the two FPGA LEDs and the two lower application buttons; capture at least one lit FPGA LED. Record the board model used. | `docs/getting_started.md` → **Verify the design on the board** |
| `efinity-device-and-top.png` | Screenshot of the Zen R4 LED Blink project with **T4F81** and the top module `led_blink_zen4_top` visible. | `docs/generating_your_first_bitstream.md` → **Compile a baseline image**, step 1 |
| `efinity-interface-designer.png` | Screenshot of Interface Designer for the same project. Point out **Check Design** and **Generate Efinity Constraints**. | `docs/generating_your_first_bitstream.md` → **Compile a baseline image**, step 2 |
| `arduino-rp2350b-settings.png` | Screenshot of the Arduino IDE **Tools** settings showing **Generic RP2350**, **RP2350B**, and **ARM**. If the menus cannot be shown together, combine tightly cropped views into one image. | `docs/tools_setup_guide.md` → **Arduino IDE** tab |
| `zen-handheld-tft.webp` | Photo of the Zen R4 and attached ILI9341 TFT in the same frame, with the handheld launcher menu visible and readable. | `examples/zen-handheld/README.md` → below **Hardware and wiring** |

## Optional images

| Filename | What to capture or draw | Where it goes |
| --- | --- | --- |
| `zen-bootsel-usb-drive.png` | Screenshot of the `RP2350` USB volume in a file manager after entering BOOTSEL. Crop to the drive name and its contents. | `docs/board_recovery.md` → USB states table |
| `zen-fpga-load-success.png` | Tight screenshot of a successful first-design load with the `mpremote` command and `CDONE = 1` visible. Capture actual output from a board. | `docs/getting_started.md` → **MicroPython** tab, **Run the configuration loader** |
| `zen-handheld-tft-wiring.svg` | Labeled wiring diagram from Zen RP2350B GPIOs to the ILI9341 TFT. Match the connections in the handheld README and label the power and ground connections. | `examples/zen-handheld/README.md` → **Hardware and wiring** |

## Handoff checklist

- Use **WebP for photos**, **PNG for screenshots**, and **SVG for diagrams**. Check that labels and menu text are legible when the image is displayed at about 700 px wide.
- For each file, include a one-sentence caption and the board revision or software version shown, where applicable. Crop screenshots to the relevant window and remove personal paths, usernames, and unrelated windows.
- Use revision-matched schematics or board drawings for pinouts. If a label, voltage limit, or connection cannot be verified, flag it in the handoff instead of guessing.
- The existing homepage photo (`assets/zen.jpg`) and Zen Link diagram (`assets/docs/zen_link_pinouts.png`) can stay in use; replacements are not needed for this batch.
