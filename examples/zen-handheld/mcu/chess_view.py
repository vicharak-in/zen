# chess_view.py - reads the Chess state from the FPGA, makes the text line for the display, and answers the engine's book requests
# Register map: chess/chess_regs.v (40 state bytes from 0x150, then {seq, busy}): board nibbles, castling/en passant, side/status/phase, cursor, last move
# Opening book: when the computer is to move, the FPGA waits a moment (bit 7 of 0x164) for a book move; this file looks the position up in
# chess_book.bin (made by fpga/model/gen_book.py with Stockfish) and writes the move (0x160..0x162) and the game ply as the tag (0x163)
import arcade_view
import fpga

# Name shown in the menu, bitstream file in the RP2350's flash and the ID the bitstream reports at 0x141
NAME = "Chess"
FILE = "chess.hex.bin"
GAME_ID = 10
# State bytes of this game and the time between frames (ms)
N = 40
FRAME_MS = arcade_view.FRAME_MS
# Link clock setting: the chess bitstream runs at 20 MHz (not 25), so the link pulses are held longer
PULSE_DELAY = 24
# Book registers (see chess_regs.v)
BK_FROM, BK_TO, BK_OK, BK_TAG, BK_REQ, BK_PLY = 0x160, 0x161, 0x162, 0x163, 0x164, 0x165
# Book file: sorted 8-byte records {key (4 bytes), move (2 bytes), weight (2 bytes)}, little endian
BOOK_FILE = "chess_book.bin"

# The book, loaded on first use (None = not loaded yet, b"" = no book file)
_book = None
# The last request answered: (ply, key), so each request is answered once
_answered = None
# A small random number generator for picking between book moves
_seed = 12345


# CRC-32 of a byte string (binascii.crc32 when the firmware has it, else a slow but small version)
def _crc32(data):
    try:
        import binascii
        return binascii.crc32(data) & 0xFFFFFFFF
    except (ImportError, AttributeError):
        c = 0xFFFFFFFF
        for b in data:
            c ^= b
            for _ in range(8):
                c = (c >> 1) ^ (0xEDB88320 if c & 1 else 0)
        return c ^ 0xFFFFFFFF


# Load the book file once (no file: no book, the engine just searches)
def _load():
    global _book
    if _book is None:
        try:
            with open(BOOK_FILE, "rb") as f:
                _book = f.read()
        except OSError:
            _book = b""
    return _book


# Key of record i of the book
def _key_at(bk, i):
    o = 8 * i
    return bk[o] | (bk[o + 1] << 8) | (bk[o + 2] << 16) | (bk[o + 3] << 24)


# The book moves of a position key as a list of (move, weight); binary search for the first record with this key
def _lookup(k):
    bk = _load()
    n = len(bk) // 8
    lo, hi = 0, n
    while lo < hi:
        mid = (lo + hi) // 2
        if _key_at(bk, mid) < k:
            lo = mid + 1
        else:
            hi = mid
    out = []
    while lo < n and _key_at(bk, lo) == k:
        o = 8 * lo
        out.append((bk[o + 4] | (bk[o + 5] << 8), bk[o + 6] | (bk[o + 7] << 8)))
        lo += 1
    return out


# Pick one of the book moves, more often the ones with a bigger weight
def _pick(moves):
    global _seed
    _seed = (_seed * 1103515245 + 12345) & 0x7FFFFFFF
    total = sum(w for _, w in moves)
    r = (_seed >> 8) % total
    for m, w in moves:
        if r < w:
            return m
        r -= w
    return moves[0][0]


# Answer a book request of the FPGA (called every frame with the state just read)
def _book_step(buf):
    global _answered
    if not (fpga.read(BK_REQ) & 0x80):
        return
    ply = fpga.read(BK_PLY)
    # Key: 32 board bytes, the castling / en passant byte and the side to move (the other bits of byte 33 are display state)
    k = _crc32(bytes(buf[0:33]) + bytes((buf[33] & 1,)))
    if _answered == (ply, k):
        return
    moves = _lookup(k)
    if moves:
        m = _pick(moves)
        fpga.write(BK_FROM, (m >> 8) & 63)
        fpga.write(BK_TO, ((m >> 2) & 63) | ((m & 3) << 6))
        fpga.write(BK_OK, 1)
    else:
        fpga.write(BK_OK, 0)
    fpga.write(BK_TAG, ply)
    _answered = (ply, k)


# Read a consistent state (see arcade_view), then answer a book request if there is one
def read_state():
    buf = arcade_view.read_state(N)
    try:
        _book_step(buf)
    except Exception:
        pass
    return buf


# The text line for the PC display
def format_line(buf):
    return arcade_view.format_line(GAME_ID, N, buf)
