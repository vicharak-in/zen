# Zen handheld

A small game console on the Vicharak Zen R8 (Trion T8F81 + RP2350B), hardware V1.0 R0.2. Each app is its own FPGA bitstream: the FPGA runs the game logic, the RP2350 loads the bitstream it is asked for, reads the game state over the Zen Link and draws it on a 2.8" ILI9341 SPI TFT (240 x 320).

**Board:** Zen R8 (T8F81) V1.0 R0.2 only. Tested on hardware. Zen R4 (T4F81) is not supported here.

## Apps

Menu order: **Tetris, Chess, Pong Lite, TinyML, Flight, Mario Lite**.

| Bitstream | App | What runs in the FPGA |
|---|---|---|
| `gb-menu` | Menu | button reading for the menu |
| `tetris-fpga` | Tetris | the full game |
| `chess-fpga` | Chess | the full chess engine (search, evaluation, transposition table); an opening book on the RP2350 answers the FPGA's book requests |
| `pong-fpga` | Pong Lite | the full game |
| `tinyml-fpga` | TinyML | int8 neural network that classifies GY-91 motion (still, shake, tilt, circle) |
| `flight-fpga` | Flight | CORDIC engine that turns the GY-91 tilt into the plane's attitude |
| `runner-fpga` | Mario Lite | the full game |

## Hardware

| Part | Connection |
|---|---|
| Button B | GPIOR_16 (onboard button 1), active low |
| Button A | GPIOR_15 (onboard button 2), active low |
| D-pad Up / Down / Left / Right | GPIOL_15 / GPIOL_16 / GPIOL_17 / GPIOL_18, each between the pin and GND (3.3 V only); weak pull-up and debouncer in the FPGA |
| TFT (ILI9341) | RP2350 SPI0: SCK 18, MOSI 19, CS 17, DC 20, RST 21 |
| GY-91 (MPU-9250) | RP2350 I2C1: SDA 22, SCL 23 |

Buttons are read at register `0x140`: bit0 B, bit1 A, bit2 Up, bit3 Down, bit4 Left, bit5 Right (1 = pressed).

## Controls

| App | Controls |
|---|---|
| Menu | Up / Down select, A start |
| Tetris | Left / Right move (hold repeats), A rotate clockwise, B rotate counter-clockwise, Up hard drop, Down soft drop |
| Chess | D-pad moves the cursor to the next piece / target square, A selects the piece and then plays the move |
| Pong Lite | Up / Down move the paddle |
| TinyML | Left / Right pick a motion, Up records 20 windows of it to `sensor-data.csv` |
| Flight | Tilt the GY-91; A recentre, Up / Down throttle, Left / Right rudder, B reset throttle and rudder |
| Mario Lite | Hold Right to run, A or Up jump (hold = higher) |
| Any app | Hold A + B for 2 s to return to the menu |

## Build and deploy

1. `.\compile-all.ps1` compiles the seven Efinity projects in `fpga\`. Ready-built bitstreams are already in `bitstream\`.
2. `.\deploy.ps1 COM7 -FpgaMpy <path to fpga.mpy>` copies the bitstreams and the MicroPython files to the board and sets the handheld to start at power-up. `fpga.mpy` is the Zen Link module from the `zink-alu` example (`firmware\RP2350`).

Free flash on the RP2350 must be above about 1.3 MB (seven bitstreams of about 173 KB each, plus the MCU files).

## Folder layout

| Folder | Contents |
|---|---|
| `fpga\<app>\` | one Efinity project per bitstream (`menu`, `tetris`, `chess`, `pong`, `tinyml`, `flight`, `runner`) |
| `fpga\<app>\sim\` | testbenches (Icarus Verilog) |
| `mcu\` | MicroPython for the RP2350: loader, launcher, TFT drawing, the view of every app, chess opening book, TinyML model |
| `bitstream\` | the bitstreams built for the T8F81 |

## Simulation

```
cd fpga/chess  && iverilog -g2005 -o tb sim/tb-ui.v chess-core.v chess-make.v chess-pst.v chess-stack.v chess-tt.v chess-kram.v && vvp tb
cd fpga/tetris && iverilog -g2012 -o tb sim/tb-tetris-pad.v tetris-pad.v && vvp tb
cd fpga/flight/sim && iverilog -g2012 -I.. -o tb tb-flight.v ../*.v && vvp tb
```
