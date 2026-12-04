# launcher_gfx.py - the Zen 8 handheld with the RP2350 doing the drawing: menu, game, menu, game, forever (same behaviour as launcher.py, but it draws instead of printing text)
# main(sink) gets the place the pictures go: sink_usb (PC window shows them, option A) or sink_tft (SPI TFT on the board, option B).
# A sink has: menu(sel, names), notice(text), error(text), game(view, buf), and the numbers PAUSE_MS and REPEAT_MENU.
import time
import fpga
import loader
import launcher

# The games, the menu bitstream and the registers are the same as in launcher.py
GAMES = launcher.GAMES
MENU_FILE = launcher.MENU_FILE
MENU_ID = launcher.MENU_ID
BTN_ADDR = launcher.BTN_ADDR
ID_ADDR = launcher.ID_ADDR
PULSE_DELAY = launcher.PULSE_DELAY
EXIT_MS = launcher.EXIT_MS
MENU_LINE_MS = launcher.MENU_LINE_MS
MENU_POLL_MS = launcher.MENU_POLL_MS
# Menu order of the handheld (names as the games and apps call themselves); anything not in the list goes at the end
ORDER = ("Tetris", "Chess", "Pong Lite", "TinyML", "Flight", "Mario Lite")


# The menu entries as (name, kind, item) in ORDER: kind is "game" or "app" (the extra apps come from sink.APPS = (name, begin, step, end) ...)
def entries(sink):
    out = [(g.NAME, "game", g) for g in GAMES] + [(a[0], "app", a) for a in sink.APPS]
    out.sort(key=lambda e: ORDER.index(e[0]) if e[0] in ORDER else len(ORDER))
    return out


# Load a bitstream and check that the right one is running; retries once if the load or the check fails (the notice goes to the screen)
def start(sink, file, want_id, pulse=PULSE_DELAY):
    for attempt in range(2):
        sink.notice("Loading " + file.split(".")[0])
        ok = loader.load(file)
        # Start the link pins and set the link clock
        fpga.init()
        if hasattr(fpga, "set_pulse_delay"):
            fpga.set_pulse_delay(pulse)
        # The link must answer and the bitstream must be the one we asked for
        # The FPGA may need a few ms before the link answers, so ask again for a short while instead of reloading
        link = False
        for _ in range(launcher.LINK_TRIES):
            link = fpga.link_ok()
            if link:
                break
            time.sleep_ms(launcher.LINK_WAIT_MS)
        got = fpga.read(ID_ADDR) if link else -1
        if ok and link and got == want_id:
            return
        why = "CDONE=%s link=%s id=%s want=%s" % (ok, link, got, want_id)
    raise RuntimeError("could not start %s (%s)" % (file, why))


# Show the menu until an entry is chosen: Up / Down move the selection, A starts it; returns the index
def run_menu(sink, names):
    start(sink, MENU_FILE, MENU_ID)
    # Selected entry, previous button bits, the time of the last picture and whether the picture is out of date
    sel = 0
    prev = 0x3F
    last = time.ticks_ms() - MENU_LINE_MS
    stale = True
    while True:
        # Buttons: bit1 = A, bit2 = Up, bit3 = Down
        bits = fpga.read(BTN_ADDR) & 0x3F
        new = bits & ~prev
        # A new press of Down / Up: move the selection (wraps around)
        if new & 8:
            sel = (sel + 1) % len(names)
            stale = True
        if new & 4:
            sel = (sel - 1) % len(names)
            stale = True
        # A new press of A: start the selected entry
        if new & 2:
            return sel
        prev = bits
        # Draw when something changed (and ten times a second when the sink wants a steady stream)
        if stale or (sink.REPEAT_MENU and time.ticks_diff(time.ticks_ms(), last) >= MENU_LINE_MS):
            last = time.ticks_ms()
            stale = False
            sink.menu(sel, names)
        time.sleep_ms(MENU_POLL_MS)


# Run one game: draw frames until A and B have been held together for EXIT_MS
def run_game(sink, game):
    start(sink, game.FILE, game.GAME_ID, getattr(game, "PULSE_DELAY", PULSE_DELAY))
    # When both buttons were first seen down together (None while not)
    both_since = None
    while True:
        # One frame
        buf = game.read_state()
        sink.game(game, buf)
        # Both buttons held long enough: back to the menu
        if (fpga.read(BTN_ADDR) & 3) == 3:
            now = time.ticks_ms()
            if both_since is None:
                both_since = now
            elif time.ticks_diff(now, both_since) >= EXIT_MS:
                sink.notice("Back to the menu")
                return
        else:
            both_since = None
        time.sleep_ms(sink.PAUSE_MS)


# Run an extra app: begin(), then step(buttons) over and over until both buttons have been held for EXIT_MS, then end()
def run_app(sink, app):
    begin, step, end = app[1], app[2], app[3]
    begin()
    both_since = None
    try:
        while True:
            # Buttons: bit 0 = B, bit 1 = A, bits 2..5 = Up, Down, Left, Right; the app uses them for its own functions
            bits = fpga.read(BTN_ADDR) & 0x3F
            step(bits)
            # A and B held together long enough: back to the menu
            if (bits & 3) == 3:
                now = time.ticks_ms()
                if both_since is None:
                    both_since = now
                elif time.ticks_diff(now, both_since) >= EXIT_MS:
                    return
            else:
                both_since = None
            time.sleep_ms(2)
    finally:
        end()


# The handheld: menu, game, menu, game, forever; an error is shown on the screen and the menu comes back
def main(sink):
    while True:
        try:
            items = entries(sink)
            sel = run_menu(sink, [e[0] for e in items])
            name, kind, item = items[sel]
            if kind == "app":
                run_app(sink, item)
            else:
                run_game(sink, item)
        except Exception as e:
            sink.error(str(e))
            time.sleep_ms(2000)
