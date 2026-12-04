# tinyml_app.py - TinyML app of the Zen handheld: the GY-91 motion is classified by the neural network running on the FPGA (tinyml.hex.bin)
# The RP2350 samples the GY-91 (MPU-9250) at 50 Hz, makes 24 features per 1 s window (mean, mean abs deviation, min, max of 6 axes),
# the FPGA runs the int8 network (model-sensor.tml), and the TFT shows the motion, the score of every class and the FPGA clock count.
# Buttons: Left / Right pick a motion, Up records 20 windows of it into sensor-data.csv (for train-sensor.py on the PC), A + B (2 s) = menu.
import time
import gfx
import tinyml_zink as tml

# Bitstream of this app and the ID it reports at 0x141
FILE = "tinyml.hex.bin"
APP_ID = 0xF2
# Model, label and recording files in the board's flash
MODEL = "model-sensor.tml"
LABELS = "labels.txt"
DATA = "sensor-data.csv"
# GY-91 on I2C1 (same wiring as the flight app)
SDA = 22
SCL = 23
ADDR = 0x68
# Samples per window and the time between samples (50 Hz, 1 s window, same as sensor_tml.py)
WINDOW = 50
PERIOD_US = 20000
# Windows saved per recording
REC_N = 20
# Scale of the raw sensor numbers: +-4 g = 8192 LSB/g, +-500 dps = 65.5 LSB/dps
ACC_LSB = 8192.0
GYR_LSB = 65.5

# Colours of the screen (index into the gfx palette)
BG, FG, DIM, ACC, BAR, REC = 0, 1, 2, 3, 4, 5
PALETTE = ((12, 14, 20), (235, 238, 245), (110, 116, 130), (90, 200, 160), (60, 120, 220), (230, 70, 70))

# The I2C bus, the labels, the sample columns, the next sample time, the button bits of the last step, the selected motion,
# the recording state (windows left, saved lines) and the last result
_i2c = None
_names = []
_cols = None
_next = 0
_prev = 0
_sel = 0
_rec_left = 0
_rec_lines = []
_err = None


# Open the GY-91: wake it, +-4 g, +-500 dps, about 40 Hz low-pass on both
def _imu_open():
    global _i2c
    from machine import I2C, Pin
    try:
        _i2c = I2C(1, sda=Pin(SDA), scl=Pin(SCL), freq=400000)
    except Exception:
        from machine import SoftI2C
        _i2c = SoftI2C(sda=Pin(SDA), scl=Pin(SCL), freq=400000)
    _i2c.writeto_mem(ADDR, 0x6B, b'\x01')    # wake, PLL clock
    _i2c.writeto_mem(ADDR, 0x1A, b'\x03')    # gyro low-pass about 41 Hz
    _i2c.writeto_mem(ADDR, 0x1B, b'\x08')    # gyro +-500 dps
    _i2c.writeto_mem(ADDR, 0x1C, b'\x08')    # accel +-4 g
    _i2c.writeto_mem(ADDR, 0x1D, b'\x03')    # accel low-pass about 41 Hz
    time.sleep_ms(50)


# 16-bit two's complement from two bytes
def _s16(h, l):
    v = (h << 8) | l
    return v - 65536 if v & 0x8000 else v


# One sample: ax, ay, az in g and gx, gy, gz in deg/s
def _sample():
    d = _i2c.readfrom_mem(ADDR, 0x3B, 14)
    return (_s16(d[0], d[1]) / ACC_LSB, _s16(d[2], d[3]) / ACC_LSB, _s16(d[4], d[5]) / ACC_LSB,
            _s16(d[8], d[9]) / GYR_LSB, _s16(d[10], d[11]) / GYR_LSB, _s16(d[12], d[13]) / GYR_LSB)


# 24 features of one window (same maths as sensor_tml.features, so recordings and the model match)
def features(cols):
    f = []
    for a in range(6):
        k = 1.0 if a < 3 else 0.01
        c = [v * k for v in cols[a]]
        m = sum(c) / len(c)
        f += [m, sum(abs(v - m) for v in c) / len(c), min(c), max(c)]
    return f


# Empty sample columns for a new window
def _new_window():
    global _cols, _next
    _cols = [[] for _ in range(6)]
    _next = time.ticks_us()


# Draw the screen frame shared by every picture: title and the help line
def _chrome(sink):
    gfx.palette(PALETTE)
    gfx.rect(0, 0, gfx.W, gfx.H, BG)
    gfx.text("TinyML on FPGA", 8, 6, ACC, 2)
    gfx.text("L/R motion  Up record  A+B menu", 8, gfx.H - 12, DIM)


# Draw a result: big label, one bar per class, FPGA clocks
def _draw_result(sink, best, scores, clocks):
    _chrome(sink)
    gfx.center(_names[best] if best < len(_names) else "?", 34, FG, 4)
    top = max(1, max(s + 128 for s in scores))
    for i, s in enumerate(scores):
        y = 84 + i * 26
        gfx.text((_names[i] if i < len(_names) else str(i))[:8], 8, y + 6, ACC if i == best else DIM)
        w = (s + 128) * 200 // top
        gfx.rect(84, y, 220, 18, BG)
        gfx.frame(84, y, 220, 18, DIM)
        gfx.rect(86, y + 2, max(0, w - 4), 14, ACC if i == best else BAR)
    gfx.text("%d FPGA clocks  rec: %s" % (clocks, _names[_sel] if _names else "-"), 8, gfx.H - 26, DIM)
    sink.flush()


# Draw the recording screen: which motion and how many windows are left
def _draw_rec(sink):
    _chrome(sink)
    gfx.center("RECORDING", 40, REC, 3)
    gfx.center(_names[_sel], 90, FG, 4)
    gfx.center("%d / %d windows" % (REC_N - _rec_left, REC_N), 150, DIM, 2)
    sink.flush()


# Draw an error message
def _draw_error(sink, text):
    _chrome(sink)
    gfx.center("TinyML error", 60, REC, 2)
    gfx.center(text[:38], 110, FG)
    sink.flush()


# Save a finished recording: old windows of the same motion are replaced, the others stay
def _save():
    label = _names[_sel]
    try:
        keep = [l for l in open(DATA) if not l.startswith(label + ",")]
    except OSError:
        keep = []
    with open(DATA, "w") as f:
        for l in keep:
            f.write(l)
        for l in _rec_lines:
            f.write(l)


# Start the app: load the bitstream, the model and the labels, open the GY-91
def begin(sink):
    global _names, _prev, _sel, _rec_left, _rec_lines, _err
    import launcher_gfx
    launcher_gfx.start(sink, FILE, APP_ID)
    _prev, _sel, _rec_left, _rec_lines, _err = 0x3F, 0, 0, [], None
    try:
        _names = [l.strip() for l in open(LABELS) if l.strip()]
        tml.start()
        tml.load(MODEL)
        _imu_open()
    except Exception as e:
        _err = str(e)
        _draw_error(sink, _err)
        return
    sink.notice("Move the board")
    _new_window()


# One step: handle the buttons, take a sample when one is due, and at the end of a window classify it (or save it while recording)
def step(sink, bits):
    global _prev, _sel, _rec_left, _rec_lines, _next
    if _err:
        return
    new = bits & ~_prev
    _prev = bits
    # Left / Right pick the motion to record, Up starts a recording (not while one runs)
    if _rec_left == 0 and _names:
        if new & 0x10:
            _sel = (_sel - 1) % len(_names)
        if new & 0x20:
            _sel = (_sel + 1) % len(_names)
        if new & 0x04:
            _rec_left, _rec_lines = REC_N, []
            _draw_rec(sink)
            _new_window()
            return
    # Not time for a sample yet
    if time.ticks_diff(time.ticks_us(), _next) < 0:
        return
    s = _sample()
    for a in range(6):
        _cols[a].append(s[a])
    _next = time.ticks_add(_next, PERIOD_US)
    if len(_cols[0]) < WINDOW:
        return
    # A full window: features, then record it or classify it on the FPGA
    f = features(_cols)
    if _rec_left:
        _rec_lines.append(_names[_sel] + "," + ",".join("%.4f" % v for v in f) + "\n")
        _rec_left -= 1
        if _rec_left == 0:
            _save()
            sink.notice("Saved %d x %s" % (REC_N, _names[_sel]))
        else:
            _draw_rec(sink)
    else:
        best, scores = tml.predict(f)
        _draw_result(sink, best, scores, tml.cycles())
    # The drawing took time, so the next window starts now
    _new_window()


# Stop the app and free its memory
def end(sink):
    global _cols, _rec_lines
    _cols, _rec_lines = None, []
