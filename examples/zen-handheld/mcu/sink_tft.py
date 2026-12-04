# sink_tft.py - option B: every picture goes to the 2.8" ILI9341 TFT (240 x 320, SPI, no touch) wired to the RP2350; no computer needed
# Wiring (edit spi_display.py to change): SCK GPIO18, MOSI GPIO19, DC GPIO20, CS GPIO17, RST GPIO21, LED to 3V3, VCC 3V3, GND. MISO and the touch pins stay unconnected.
import gc
import time
import sys
import micropython
import framebuf
import gfx
import render
import spi_display

# Rotation of the picture: 90 = landscape, 270 = landscape upside down (use it when the picture is turned the wrong way)
ROTATION = 90
# Rows sent per SPI transfer: 16 rows of 320 pixels x 2 bytes = 10 KB of RAM
STRIP = 16
# Pause between frames (ms) and no repeated menu: the menu is only sent when it changes
PAUSE_MS = 2
REPEAT_MENU = False

# The display and the buffers for the colour conversion are made on first use
disp = None
strip = None
strip_fb = None
pal_buf = None
pal_fb = None
# The last menu that was drawn, to skip identical ones
_last_menu = None


# Open the display and make the buffers
def _open():
    global disp, strip, strip_fb, pal_buf, pal_fb
    disp = spi_display.Display("ili9341_240x320", ROTATION)
    strip = bytearray(gfx.W * STRIP * 2)
    strip_fb = framebuf.FrameBuffer(strip, gfx.W, STRIP, framebuf.RGB565)
    pal_buf = bytearray(32)
    pal_fb = framebuf.FrameBuffer(pal_buf, 16, 1, framebuf.RGB565)


# Send the finished picture: the palette is put in the byte order the display wants (high byte first), then the 4-bit picture is turned into
# RGB565 strip by strip by blit() with that palette, and each strip goes out over SPI
def flush():
    if disp is None:
        _open()
    for i in range(16):
        v = gfx.rgb565(gfx.pal[i])
        pal_buf[2 * i] = v >> 8
        pal_buf[2 * i + 1] = v & 255
    for y0 in range(0, gfx.H, STRIP):
        strip_fb.blit(gfx.fb, 0, -y0, -1, pal_fb)
        disp.blit(strip, 0, y0, gfx.W, STRIP)


# The menu (only when it changed)
def menu(sel, names):
    global _last_menu
    if _last_menu == sel:
        return
    _last_menu = sel
    render.menu(sel, names)
    flush()


# A short message
def notice(text):
    global _last_menu
    _last_menu = None
    render.notice(text)
    flush()


# An error message
def error(text):
    global _last_menu
    _last_menu = None
    render.error(text)
    flush()


# One frame of a game from its state bytes
def game(view, buf):
    render.game(view.GAME_ID, buf)
    flush()


# Flight simulator app: loads the flight bitstream (the FPGA runs the CORDIC engine), then flight.py reads the GY-91 and draws the plane
FLIGHT_FILE = "flight.hex.bin"
FLIGHT_ID = 0xF1


# Start the flight app: load its bitstream, check it, make the flight object
def flight_begin():
    global _last_menu
    if disp is None:
        _open()
    import launcher_gfx
    import flight
    launcher_gfx.start(sys.modules[__name__], FLIGHT_FILE, FLIGHT_ID)
    flight.begin(disp, True)
    _last_menu = None


# One flight step (A recentres, the app draws one frame)
def flight_step(bits):
    import flight
    flight.step(bits)


# Stop the flight app and free its memory
def flight_end():
    global _last_menu
    import flight
    flight.end()
    _last_menu = None


# TinyML app: loads the TinyML bitstream (the FPGA runs the neural network), tinyml_app.py reads the GY-91 and draws the result
def tinyml_begin():
    global _last_menu
    if disp is None:
        _open()
    import tinyml_app
    tinyml_app.begin(sys.modules[__name__])
    _last_menu = None


# One TinyML step (Left / Right pick a motion, Up records it)
def tinyml_step(bits):
    import tinyml_app
    tinyml_app.step(sys.modules[__name__], bits)


# Stop the TinyML app and free its memory
def tinyml_end():
    global _last_menu
    import tinyml_app
    tinyml_app.end(sys.modules[__name__])
    _last_menu = None


# The extra apps of the menu (name, begin, step, end)
APPS = (("TinyML", tinyml_begin, tinyml_step, tinyml_end), ("Flight", flight_begin, flight_step, flight_end))
