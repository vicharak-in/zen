# flight.py - flight game of the Zen handheld: GY-91 tilt -> FPGA CORDIC engine -> red plane in a blue sky on the TFT
# Game: tilt the board to fly the plane through the gold RINGS (points, and a streak bonus) and dodge the dark STORM clouds (3 lives).
# The score also grows with distance, and the speed rises with time. Best score is kept in flight_best.txt.
# Buttons (bits of register 0x140): A recentres (and restarts after GAME OVER), B resets throttle and rudder,
# Up / Down = throttle (speed and score rate), Left / Right = rudder (yaws the plane)
# Used by sink_tft.py (menu entry "Flight"): begin(disp) / step(bits) / end(). It needs cordic.py next to it.
# Standalone test without any bitstream (software CORDIC on the RP2350):  import flight; flight.test()
import time
from math import sqrt
import cordic

# ---------------------------------------------------------------- wiring / tuning (change here)
SDA, SCL = 22, 23                       # GY-91 on I2C1
PIN_SCK, PIN_MOSI, PIN_DC, PIN_CS, PIN_RST = 18, 19, 20, 17, None   # TFT (PIN_RST = None if tied to 3V3)
BAUD = 40_000_000                       # SPI speed while flying (the menu uses 20 MHz); if the picture shows noise, use 30_000_000 or 20_000_000
MADCTL = 0x28                           # landscape; try 0xE8 / 0x68 / 0xA8 if the picture is rotated or mirrored
RB_SWAP = False                         # True if the plane looks blue and the sky red
AXES = (0, 1, 2)                        # which sensor axis is (ax forward, ay right, az up)
SIGN = (1, 1, 1)                        # flip a sign if tilting the board moves the plane the wrong way
W, H = 320, 240                        # the screen
VW, VH = 200, 136                       # the flight window that is redrawn and sent every frame (smaller = faster)
VX, VY = (W - VW) // 2, (H - VH) // 2
FOCUS = 190                             # perspective strength
DIST = 3 * 16384 + 16384 // 2           # camera distance behind the plane (16384 = 1.0)
N_CLOUDS = 3                            # fewer, smaller clouds: the big close-up ones were the slowest thing to draw
VIEW_C, VIEW_S = 0.8192, 0.5736         # camera looks down 35 degrees from above and behind
# Game tuning (distances are in the same units as the clouds: the plane flies at about z = 3.5)
LIVES = 3
RING_R, ROCK_R, PLANE_R = 0.55, 0.40, 0.32     # ring radius, storm cloud radius, half width of the plane
SPAWN_Z = 9.0                           # new rings and storms appear this far away
SPEED0, SPEED_MAX_ADD = 1.8, 1.4        # units per second at the start, and how much it rises over the first minute
BEST_FILE = "flight_best.txt"


def rgb(r, g, b):
    if RB_SWAP: r, b = b, r
    v = ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3)
    return bytes((v >> 8, v & 255))


# ---------------------------------------------------------------- tiny 5 x 7 font for the score display
_G = {
    "0": ".###.#...##..###.#.###..##...#.###.", "1": "..#...##....#....#....#....#...###.", "2": ".###.#...#....#...#...#...#...#####",
    "3": ".###.#...#....#..##.....##...#.###.", "4": "...#...##..#.#.#..#.#####...#....#.", "5": "#####.#....####.....#....##...#.###.",
    "6": "..##..#...#....####.#...##...#.###.", "7": "#####....#...#...#...#....#....#...", "8": ".###.#...##...#.###.#...##...#.###.",
    "9": ".###.#...##...#.####....#...#..##..", "A": ".###.#...##...#######...##...##...#", "B": "####.#...##...#####.#...##...#####.",
    "C": ".###.#...##....#....#....#...#.###.", "E": "#####.#....#....####.#....#....#####", "G": ".###.#...##....#.####...##...#.###.",
    "M": "#...###.###.#.##.#.##...##...##...#", "N": "#...###..##.#.##..###...##...##...#", "O": ".###.#...##...##...##...##...#.###.",
    "P": "####.#...##...#####.#....#....#....", "R": "####.#...##...#####.#.#..#..#.#...#", "S": ".#####.....#.....###.....#.....#####.",
    "T": "#####..#....#....#....#....#....#..", "V": "#...##...##...##...##...#.#.#...#..", "W": "#...##...##...##.#.##.#.###.##...#",
    "Y": "#...##...#.#.#...#....#....#....#..", "x": ".....#...#.#.#...#...#.#.#...#.....",
}
FONT = {}
for _k, _v in _G.items():                       # 35 characters per glyph: 7 rows of 5 pixels, # = on
    _v = (_v + "." * 35)[:35]
    FONT[_k] = tuple(sum((1 << (4 - c)) for c in range(5) if _v[r * 5 + c] == "#") for r in range(7))
del _G


# Draw text into an RGB565 buffer of size bw x bh (col = 2 bytes), each font pixel is a scale x scale square
def draw_text(buf, bw, bh, s, x, y, col, scale=1):
    for ch in s:
        g = FONT.get(ch)
        if g:
            for r in range(7):
                bits = g[r]
                c = 0
                while c < 5:
                    if (bits >> (4 - c)) & 1:
                        c0 = c
                        while c < 5 and (bits >> (4 - c)) & 1:
                            c += 1
                        xa = max(0, x + c0 * scale)
                        xb = min(bw, x + c * scale)
                        for k in range(scale):
                            yy = y + r * scale + k
                            if 0 <= yy < bh and xb > xa:
                                buf[(yy * bw + xa) * 2:(yy * bw + xb) * 2] = col * (xb - xa)
                    else:
                        c += 1
        x += 6 * scale


# Width of a text in pixels
def text_w(s, scale=1):
    return len(s) * 6 * scale - scale


# ---------------------------------------------------------------- plane faces (vertex indices from gen.py)
FACES = ((0, 3, 1), (0, 2, 3), (0, 1, 4), (0, 4, 2), (3, 1, 5), (2, 3, 5), (1, 4, 5), (4, 2, 5),
         (8, 6, 10), (9, 11, 7), (16, 14, 5), (17, 5, 15), (13, 12, 18))


# ---------------------------------------------------------------- engine back ends (same API)
class SoftEngine:
    """CORDIC on the RP2350 (reference model, identical results to the FPGA)."""
    def run(self, ax, ay, az, yaw, rt, pt):
        return cordic.run(ax, ay, az, yaw, rt, pt)
    def buttons(self):
        return 0


class FpgaEngine:
    """CORDIC on the FPGA: write raw IMU values, start, read angles and rotated vertices over the Zen Link."""
    def __init__(self):
        import fpga
        self.f = fpga
        self.out = bytearray(6 * cordic.NV)
        self.inb = bytearray(12)
    def run(self, ax, ay, az, yaw, rt, pt):
        f = self.f
        b = self.inb
        for i, v in enumerate((ax, ay, az, yaw, rt, pt)):
            b[2 * i] = v & 255
            b[2 * i + 1] = (v >> 8) & 255
        f.write_block(0x100, b)
        f.write(0x10C, 1)
        for _ in range(200):                      # job takes ~50 us; the link is slower than that
            if not (f.read(0x20) & 1):
                break
        t = bytearray(4)
        f.read_block(0x110, t)
        f.read_block(0x200, self.out)
        o = self.out
        vs = []
        for i in range(cordic.NV):
            k = 6 * i
            vs.append((cordic.s16(o[k] | o[k + 1] << 8), cordic.s16(o[k + 2] | o[k + 3] << 8),
                       cordic.s16(o[k + 4] | o[k + 5] << 8)))
        return t[0] | t[1] << 8, t[2] | t[3] << 8, vs
    def buttons(self):
        return self.f.read(0x140)


# ---------------------------------------------------------------- GY-91 accelerometer (MPU-9250 at 0x68)
class Imu:
    def __init__(self):
        from machine import I2C, Pin
        try:
            self.i2c = I2C(1, sda=Pin(SDA), scl=Pin(SCL), freq=400000)
        except Exception:
            from machine import SoftI2C
            self.i2c = SoftI2C(sda=Pin(SDA), scl=Pin(SCL), freq=400000)
        self.i2c.writeto_mem(0x68, 0x6B, b'\x01')    # wake, PLL clock
        self.i2c.writeto_mem(0x68, 0x1C, b'\x00')    # +-2 g
        self.i2c.writeto_mem(0x68, 0x1D, b'\x04')    # accel low-pass about 20 Hz
        time.sleep_ms(50)
        self.a = [0, 0, 16384]
    def read(self):
        d = self.i2c.readfrom_mem(0x68, 0x3B, 6)
        raw = [cordic.s16(d[0] << 8 | d[1]), cordic.s16(d[2] << 8 | d[3]), cordic.s16(d[4] << 8 | d[5])]
        v = [raw[AXES[i]] * SIGN[i] for i in range(3)]
        a = self.a
        for i in range(3):                           # light smoothing (1/2 weight)
            a[i] += (v[i] - a[i]) >> 1
        return a[0], a[1], a[2]


# ---------------------------------------------------------------- renderer (works on the RP2350 and on a PC)
class Scene:
    def __init__(self, seed=1):
        self.fb = bytearray(VW * VH * 2)
        self.sky = rgb(60, 130, 215)                 # solid blue sky: the window blends into the rest of the screen
        self.seed = seed
        self.clouds = [self._new_cloud(True) for _ in range(N_CLOUDS)]
        self.white = rgb(250, 250, 255)
        self.shade = rgb(205, 218, 240)
        self.gold = rgb(255, 205, 40)
        self.dark = rgb(55, 60, 85)
        self.dark2 = rgb(90, 96, 120)
        self.skycur = self.sky
        self.red = [rgb(int(240 * k), int(25 * k), int(25 * k)) for k in (0.35, 0.45, 0.55, 0.65, 0.75, 0.85, 0.95, 1.0)]

    @staticmethod
    def skyrow(rows):
        return rgb(60, 130, 215) * (W * rows)

    def rnd(self):                                   # tiny LCG: no 'random' module needed
        self.seed = (self.seed * 1103515245 + 12345) & 0x7FFFFFFF
        return (self.seed >> 8) / 8388608.0

    def _new_cloud(self, anywhere=False):
        z = 1.2 + self.rnd() * 6.0 if anywhere else 7.0 + self.rnd() * 1.5
        return [(self.rnd() - 0.5) * 9.0, (self.rnd() - 0.5) * 5.0, z, 0.5 + self.rnd() * 0.7]

    def step_clouds(self, speed, dx, dy):
        for c in self.clouds:
            c[2] -= speed
            c[0] += dx
            c[1] += dy
            if c[2] < 1.6:                           # respawn before it gets huge (huge clouds are slow to draw)
                c[:] = self._new_cloud()

    def hspan(self, y, x0, x1, col):
        if y < 0 or y >= VH: return
        if x0 < 0: x0 = 0
        if x1 > VW - 1: x1 = VW - 1
        if x1 < x0: return
        o = (y * VW + x0) * 2
        self.fb[o:o + (x1 - x0 + 1) * 2] = col * (x1 - x0 + 1)

    def disc(self, cx, cy, r, col):
        for dy in range(-r, r + 1):
            h = int(sqrt(r * r - dy * dy))
            self.hspan(cy + dy, cx - h, cx + h, col)

    def draw_cloud(self, c):
        z = c[2]
        s = FOCUS / (z * 1.0)
        cx = VW // 2 + int(c[0] * s)
        cy = VH // 2 + int(c[1] * s)
        r = int(c[3] * s * 0.55)
        if r < 2 or r > 70 or cx < -3 * r or cx > VW + 3 * r or cy < -2 * r or cy > VH + 2 * r:
            return
        for ox, oy, k in ((-1.1, 0.25, 0.8), (1.1, 0.25, 0.75), (0, 0.35, 0.7), (-0.55, -0.15, 0.85), (0.5, -0.2, 0.9)):
            self.disc(cx + int(ox * r), cy + int(oy * r), max(2, int(r * k)), self.white)

    def draw_ring(self, o):
        s = FOCUS / o[3]
        cx, cy = VW // 2 + int(o[1] * s), VH // 2 + int(o[2] * s)
        r = int(RING_R * s)
        if r < 2 or cx < -r or cx > VW + r or cy < -r or cy > VH + r:
            return
        self.disc(cx, cy, r, self.gold)
        self.disc(cx, cy, max(1, r - max(2, r // 4)), self.skycur)

    def draw_rock(self, o):
        s = FOCUS / o[3]
        cx, cy = VW // 2 + int(o[1] * s), VH // 2 + int(o[2] * s)
        r = int(ROCK_R * s)
        if r < 2 or cx < -2 * r or cx > VW + 2 * r or cy < -2 * r or cy > VH + 2 * r:
            return
        self.disc(cx - r // 2, cy + r // 5, max(2, r * 3 // 4), self.dark2)
        self.disc(cx + r // 2, cy + r // 5, max(2, r * 3 // 4), self.dark2)
        self.disc(cx, cy, r, self.dark)
        self.disc(cx - r // 3, cy - r // 3, max(1, r // 3), self.dark2)

    def tri(self, a, b, c, col):
        if a[1] > b[1]: a, b = b, a
        if b[1] > c[1]: b, c = c, b
        if a[1] > b[1]: a, b = b, a
        x0, y0 = a; x1, y1 = b; x2, y2 = c
        if y2 == y0: return
        for y in range(max(y0, 0), min(y2, VH - 1) + 1):
            xa = x0 + (x2 - x0) * (y - y0) // (y2 - y0)
            if y < y1:
                xb = x0 + (x1 - x0) * (y - y0) // (y1 - y0) if y1 != y0 else x1
            else:
                xb = x1 + (x2 - x1) * (y - y1) // (y2 - y1) if y2 != y1 else x1
            if xa > xb: xa, xb = xb, xa
            self.hspan(y, xa, xb, col)

    def draw_plane(self, vs, ox, oy, dist):
        pts = []
        vw = []
        for x, y, z in vs:                           # fixed camera tilt (plain integers, same on PC and MCU)
            vw.append((x, int(y * VIEW_C + z * VIEW_S), int(z * VIEW_C - y * VIEW_S)))
        vs = vw
        for x, y, z in vs:
            zc = z + dist
            pts.append((VW // 2 + ox + x * FOCUS // zc, VH // 2 + oy - y * FOCUS // zc, zc))
        order = []
        for f in FACES:
            order.append((-(pts[f[0]][2] + pts[f[1]][2] + pts[f[2]][2]), f))
        order.sort()
        for _, f in order:
            a, b, c = f
            va, vb, vc = vs[a], vs[b], vs[c]
            ux, uy, uz = vb[0] - va[0], vb[1] - va[1], vb[2] - va[2]
            wx, wy, wz = vc[0] - va[0], vc[1] - va[1], vc[2] - va[2]
            nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
            ln = sqrt(nx * nx + ny * ny + nz * nz) or 1.0
            lit = abs(0.35 * nx + 0.85 * ny - 0.4 * nz) / ln          # light from above-left-behind
            self.tri(pts[a][:2], pts[b][:2], pts[c][:2], self.red[min(7, int(lit * 8))])

    def frame(self, vs, ox, oy, dist, objs=(), zp=3.5, show_plane=True, sky=None):
        fb = self.fb
        self.skycur = sky or self.sky
        row = self.skycur * VW
        n = len(row)
        fb[0:n] = row                                # sky: one row, then doubled until the buffer is full
        while n < len(fb):
            m = min(n, len(fb) - n)
            fb[n:n + m] = fb[0:m]
            n += m
        for c in sorted(self.clouds, key=lambda c: -c[2]):
            self.draw_cloud(c)
        far = sorted([o for o in objs if o[3] >= zp], key=lambda o: -o[3])      # rings and storms behind the plane, far to near
        near = sorted([o for o in objs if o[3] < zp], key=lambda o: -o[3])      # the ones the plane has just passed
        for o in far:
            (self.draw_ring if o[0] == 0 else self.draw_rock)(o)
        if show_plane:
            self.draw_plane(vs, ox, oy, dist)
        for o in near:
            (self.draw_ring if o[0] == 0 else self.draw_rock)(o)
        return self.fb


# ---------------------------------------------------------------- ILI9341 (self-contained, no other module needed)
# ---------------------------------------------------------------- game logic
DEG = 65536 / 360.0
HUD_Y, HUD_H = 8, 40                     # the score strip above the flight window (rows 8 to 47 of the screen)


def pose(roll_deg, pitch_deg):
    """Tilt -> flight: bank slides the plane sideways and yaws it into the turn, nose-down tilt flies it forward."""
    ox = int(max(-60, min(60, -roll_deg * 2.0)))
    oy = int(max(-40, min(40, pitch_deg * 1.4)))
    dist = int(DIST + max(-20000, min(30000, pitch_deg * 700)))
    yaw = int(-roll_deg * 0.35 * DEG) & 0xFFFF
    return ox, oy, dist, yaw


class Flight:
    # Set up the engine, the sensor, the scene and the game; paint the sky; calibrate level
    def __init__(self, disp, use_fpga):
        self.disp = disp
        self.eng = FpgaEngine() if use_fpga else SoftEngine()
        self.imu = Imu()
        self.scene = Scene()
        self.yaw = 0
        self.prev = 3
        self.thr = 1.0                               # throttle factor (speed and score rate)
        self.rud = 0.0                               # rudder angle in degrees
        self.tr = self.tp = 0
        self.last_r = self.last_p = 0
        self.hud_buf = bytearray(W * HUD_H * 2)
        self.sky = rgb(60, 130, 215)
        self.red_sky = rgb(215, 85, 85)
        self.green_sky = rgb(70, 175, 150)
        self.best = self.load_best()
        # faster SPI while flying; the menu speed is restored by end()
        self.old_baud = None
        try:
            import spi_display
            self.old_baud = spi_display.BAUD
            disp.spi.init(baudrate=BAUD)
        except Exception:
            pass
        # paint the whole screen sky blue once; afterwards only the window and the score strip are sent
        band = Scene.skyrow(16)
        for y in range(0, H, 16):
            disp.blit(band, 0, y, W, 16)
        self.n, self.t0 = 0, time.ticks_ms()
        # level calibration: hold the board flat for the first half second
        sr = sp = 0
        for _ in range(16):
            r, p, _v = self.eng.run(*self.imu.read(), 0, 0, 0)
            sr += cordic.s16(r); sp += cordic.s16(p)
            time.sleep_ms(30)
        self.rt, self.pt = (sr // 16) & 0xFFFF, (sp // 16) & 0xFFFF
        self.reset_game()

    # Best score from flash (0 if there is none yet)
    def load_best(self):
        try:
            with open(BEST_FILE) as f:
                return int(f.read().strip() or 0)
        except Exception:
            return 0

    # Save a new best score (ignore errors, the game goes on)
    def save_best(self):
        try:
            with open(BEST_FILE, "w") as f:
                f.write(str(self.best))
        except Exception:
            pass

    # New game: score, lives, streak and the rings / storms all start again
    def reset_game(self):
        self.score = 0.0
        self.lives = LIVES
        self.streak = 0
        self.rings = 0
        self.objs = []                               # [kind (0 ring, 1 storm), x, y, z, done]
        self.travel = 0.0                            # distance flown since the last spawn
        self.gap = 1.6                               # distance to the next spawn
        self.elapsed = 0.0
        self.inv = 0.0                               # invulnerable time after a hit (the plane blinks)
        self.flash = 0.0                             # sky colour flash: red = hit, green = ring
        self.flash_col = self.sky
        self.over = False
        self.new_best = False
        self.hud_key = None
        self.hud_t = 0
        self.tlast = time.ticks_ms()

    # Add a ring or a storm cloud at the far end, at a random place the plane can reach
    def spawn(self):
        sc = self.scene
        kind = 0 if sc.rnd() < 0.55 else 1
        x = (sc.rnd() - 0.5) * 2.0
        y = (sc.rnd() - 0.5) * 1.3
        self.objs.append([kind, x, y, SPAWN_Z, False])
        d = min(1.0, self.elapsed / 90.0)            # difficulty 0..1: gaps shrink from 1.6 to 1.0
        self.gap = 1.6 - 0.6 * d + sc.rnd() * 0.4

    # Move the rings and storms, spawn new ones, and test the plane against the ones that reach it
    def update_world(self, dt, v, zp, ox, oy):
        px, py = ox * zp / FOCUS, oy * zp / FOCUS    # plane position in world units at its depth
        self.travel += v * dt
        if self.travel >= self.gap:
            self.travel -= self.gap
            self.spawn()
        keep = []
        for o in self.objs:
            o[3] -= v * dt
            if not o[4] and o[3] <= zp:
                o[4] = True
                d2 = (o[1] - px) ** 2 + (o[2] - py) ** 2
                if o[0] == 0:
                    if d2 < (RING_R - 0.08) ** 2:                        # flew through the ring
                        self.streak += 1
                        self.rings += 1
                        self.score += 50 + 10 * min(self.streak - 1, 10)
                        self.flash, self.flash_col = 0.12, self.green_sky
                    else:                                                # missed it: the streak is lost
                        self.streak = 0
                elif self.inv <= 0 and d2 < (ROCK_R + PLANE_R) ** 2:    # hit a storm cloud
                    self.lives -= 1
                    self.streak = 0
                    self.inv = 1.6
                    self.flash, self.flash_col = 0.3, self.red_sky
                    if self.lives <= 0:
                        self.over = True
            if o[3] > zp - 1.2:
                keep.append(o)
        self.objs = keep

    # Redraw the score strip above the flight window (only when something changed, it is sent over SPI)
    def draw_hud(self, now, force=False):
        key = (int(self.score), self.lives, self.streak, self.best)
        changed_fast = self.hud_key is None or key[1:] != self.hud_key[1:]
        if not force and not changed_fast and (key == self.hud_key or time.ticks_diff(now, self.hud_t) < 250):
            return
        self.hud_key, self.hud_t = key, now
        b = self.hud_buf
        n = W * 2
        b[0:n] = self.sky * W
        while n < len(b):
            m = min(n, len(b) - n)
            b[n:n + m] = b[0:m]
            n += m
        white, gold = rgb(255, 255, 255), rgb(255, 215, 60)
        draw_text(b, W, HUD_H, "SCORE %d" % key[0], 8, 4, white, 2)
        draw_text(b, W, HUD_H, "BEST %d" % key[3], 8, 24, rgb(215, 230, 255), 1)
        if self.streak >= 2:
            t = "x%d" % self.streak
            draw_text(b, W, HUD_H, t, (W - text_w(t, 2)) // 2 + 20, 4, gold, 2)
        for i in range(LIVES):                       # lives: red squares, grey when lost
            col = rgb(235, 40, 40) if i < self.lives else rgb(40, 90, 150)
            x0 = W - 24 - i * 20
            for yy in range(6, 18):
                b[(yy * W + x0) * 2:(yy * W + x0 + 12) * 2] = col * 12
        self.disp.blit(b, 0, HUD_Y, W, HUD_H)

    # Put GAME OVER, the score and the best score on top of the last picture
    def draw_over(self, fb):
        white, shadow, gold = rgb(255, 255, 255), rgb(20, 30, 60), rgb(255, 215, 60)
        lines = [("GAME OVER", 3, white, 14), ("SCORE %d" % int(self.score), 2, white, 52),
                 ("NEW BEST" if self.new_best else "BEST %d" % self.best, 2, gold if self.new_best else white, 74),
                 ("PRESS A", 2, white, 104)]
        for t, sc, col, y in lines:
            x = (VW - text_w(t, sc)) // 2
            draw_text(fb, VW, VH, t, x + 1, y + 1, shadow, sc)
            draw_text(fb, VW, VH, t, x, y, col, sc)

    # One frame: read the buttons and the sensor, run the engine, update and draw the game
    def step(self, bits=0):
        now = time.ticks_ms()
        a_pressed = bool(bits & 2) and not self.prev & 2
        if self.over:                                # waiting on the GAME OVER screen: A starts a new game
            self.prev = bits
            if a_pressed:
                self.reset_game()
            else:
                time.sleep_ms(20)
                return
        elif a_pressed:                              # A: level again
            self.rt, self.pt = self.last_r, self.last_p
        # B resets the throttle and the rudder
        if bits & 1:
            self.thr, self.rud = 1.0, 0.0
        # Up / Down change the throttle, Left / Right steer the rudder (it springs back to zero when released)
        if bits & 4: self.thr = min(2.5, self.thr + 0.05)
        if bits & 8: self.thr = max(0.4, self.thr - 0.05)
        want = (25.0 if bits & 32 else 0.0) - (25.0 if bits & 16 else 0.0)
        self.rud += (want - self.rud) * 0.25
        self.prev = bits
        dt = min(0.12, max(0.01, time.ticks_diff(now, self.tlast) / 1000.0))
        self.tlast = now
        ax, ay, az = self.imu.read()
        r, p, vs = self.eng.run(ax, ay, az, self.yaw, self.rt, self.pt)
        self.last_r, self.last_p = r, p
        roll = cordic.s16(r - self.rt) / DEG
        pitch = cordic.s16(p - self.pt) / DEG
        ox, oy, dist, yaw = pose(roll, pitch)
        self.yaw = (yaw + int(self.rud * DEG)) & 0xFFFF
        # game: speed rises over the first minute; score grows with distance flown
        self.elapsed += dt
        v = (SPEED0 + SPEED_MAX_ADD * min(1.0, self.elapsed / 60.0) + max(0.0, pitch) * 0.02) * self.thr
        self.score += v * dt * 4.0
        self.inv = max(0.0, self.inv - dt)
        self.update_world(dt, v, dist / 16384.0, ox, oy)
        self.scene.step_clouds(v * dt * 0.5, -roll * 0.0009, pitch * 0.0007)
        sky = None
        if self.flash > 0:
            self.flash -= dt
            sky = self.flash_col
        show_plane = self.inv <= 0 or int(self.inv * 8) % 2 == 0
        t1 = time.ticks_ms()
        fb = self.scene.frame(vs, ox, oy, dist, self.objs, dist / 16384.0, show_plane, sky)
        if self.over:
            if int(self.score) > self.best:
                self.best, self.new_best = int(self.score), True
                self.save_best()
            self.draw_over(fb)
        t2 = time.ticks_ms()
        self.disp.blit(fb, VX, VY, VW, VH)
        self.draw_hud(now, self.over)
        self.tr, self.tp = time.ticks_diff(t2, t1), time.ticks_diff(time.ticks_ms(), t2)
        self.n += 1
        if self.n % 20 == 0:
            now = time.ticks_ms()
            print("flight %.1f fps  draw %d ms  send %d ms  score %d  lives %d" % (20000.0 / time.ticks_diff(now, self.t0), self.tr, self.tp, int(self.score), self.lives))
            self.t0 = now

    # Give the menu its normal SPI speed back
    def close(self):
        try:
            if self.old_baud:
                self.disp.spi.init(baudrate=self.old_baud)
        except Exception:
            pass


fl = None


def begin(disp, use_fpga=True):
    """Start the app (the flight bitstream must already be loaded when use_fpga is True)."""
    global fl
    import gc
    gc.collect()
    fl = Flight(disp, use_fpga)


def step(bits):
    fl.step(bits)


def end():
    global fl
    if fl:
        fl.close()
    fl = None
    import gc
    gc.collect()


def test(use_fpga=False):
    """Run on its own from the REPL (software CORDIC, no bitstream); stop with Ctrl-C."""
    import spi_display
    begin(spi_display.Display("ili9341_240x320", 90), use_fpga)
    while True:
        step(0)
