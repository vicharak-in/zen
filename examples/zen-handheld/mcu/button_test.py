# button_test.py - checks the six buttons: loads the menu bitstream and prints every change of the buttons (Ctrl-C to stop)
# Run from the PC without copying:  python -m mpremote connect COM7 run mcu\button_test.py   (needs menu.hex.bin and fpga.mpy on the board)
# The two LEDs on the board follow B (LED 1) and A (LED 2) as well
import time
import fpga
import loader

# Names of the bits of register 0x140, in bit order
NAMES = ("B", "A", "Up", "Down", "Left", "Right")


# Load the menu bitstream and start the link
def setup():
    loader.load("menu.hex.bin")
    fpga.init()
    if hasattr(fpga, "set_pulse_delay"):
        fpga.set_pulse_delay(16)
    # The FPGA needs a moment before the link answers
    for _ in range(20):
        if fpga.link_ok():
            break
        time.sleep_ms(10)
    print("link ok:", fpga.link_ok(), " bitstream id:", fpga.read(0x141), "(1 = menu)")


# Print the pressed buttons whenever they change
def run():
    setup()
    last = -1
    while True:
        bits = fpga.read(0x140) & 0x3F
        if bits != last:
            last = bits
            down = [NAMES[i] for i in range(6) if bits & (1 << i)]
            print("%02x  pressed: %s" % (bits, " + ".join(down) if down else "-"))
        time.sleep_ms(10)


run()
