# pong_view.py - reads the Pong Lite state from the FPGA and makes the text line for the display
# Register map: pong/pong_regs.v (9 state bytes from 0x150, then {seq, busy})
import arcade_view

# Name shown in the menu, bitstream file in the RP2350's flash and the ID the bitstream reports at 0x141
NAME = "Pong Lite"
FILE = "pong.hex.bin"
GAME_ID = 6
# State bytes of this game and the time between frames (ms)
N = 9
FRAME_MS = arcade_view.FRAME_MS


# Read a consistent state (see arcade_view)
def read_state():
    return arcade_view.read_state(N)


# The text line for the PC display
def format_line(buf):
    return arcade_view.format_line(GAME_ID, N, buf)
