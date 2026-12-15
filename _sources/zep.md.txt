# Zen Expansion Port (ZEP)

ZEP is the pair of 16-contact connectors that lets a carrier board or add-on Hat connect to Zen. Some contacts go to the RP2350B microcontroller and others go to the Trion FPGA. Choose the contacts according to which chip will control your peripheral: use an MCU GPIO for firmware-driven I/O, or an FPGA pad for a signal generated or sampled by your RTL. [Zen Link](zen_link.md) is the separate internal bus that lets those two chips talk to each other.

## Locate the connectors and select a signal

View Zen from the component side, with USB-C at the top. ZEP is at the opposite end. The triangle beside each connector marks **pin 1**; the left and right connectors are each numbered from 1 to 16. Use **side and number together** when labeling a schematic: “right pin 2” and “left pin 2” connect to different chips.

| Contact | Connection on Zen | How to use the name |
| --- | --- | --- |
| Left pin 2 | FPGA `IOR_23` | Route your RTL port to the corresponding FPGA pad in Efinity. |
| Right pin 2 | `MCU_0` → RP2350B GPIO 34 | Use **GPIO 34** in firmware. `MCU_0` is the expansion connector's alias. |
| Right pin 12 | FPGA `IOR_20` | The right connector carries FPGA signals as well as MCU signals. |
| Pins 1, 15 and 16 on either connector | `3V3`, `GND` and `VIN`, respectively | Identify the supply and ground contacts before choosing signal pins. `VIN` and `3V3` are distinct rails. |

For all 32 contacts, see the {ref}`ZEP pinout diagram <zep-pinout>` or {download}`download the expansion pinout sheet (PDF) <../assets/docs/zep-pinout-reference.pdf>`.

(zep-mechanical)=
## Mechanical drawing and connector spacing

Use the drawing below to position the two mating connectors relative to the Zen PCB. Dimensions are in millimetres. **1.27 mm** is the pitch *along* each ZEP connector; **16.00 mm** is the distance *between* connector centerlines. The **2.54 mm** pitch shown on the outer board edges belongs to a different row of contacts.

```{figure} ../assets/docs/zen-mechanical-drawing.png
:alt: Dimensioned component-side drawing of the Zen PCB showing the outline, USB-C overhang and both 16-contact ZEP connectors
:width: 680px

Zen board and ZEP mechanical reference, component side with USB-C at the top.
```

{download}`Download the original dimensioned mechanical drawing (PDF) <../assets/docs/zen-mechanical-drawing.pdf>`

| Feature | Dimension |
| --- | ---: |
| PCB outline, length × width | 71.00 × 27.00 mm |
| ZEP connector centerline spacing | 16.00 mm |
| Contact pitch within each ZEP connector | 1.27 mm |
| First-to-last contact span (15 intervals) | 19.05 mm |

When laying out a carrier, check which side of the mating PCB your CAD tool is displaying. Match both pin-1 marks before routing. Use the dimensioned PDF for placement and the mating connector’s datasheet for its land pattern and stack height.
