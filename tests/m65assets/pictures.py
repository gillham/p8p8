# The pictures and the sound that tests/m65assets.sh converts: an RGBA arena with mirrored
# cells, a palette picture of two sprite frames, an RGB sheet, a WAV.  Usage: pictures.py <directory>
import struct, sys, zlib, wave, math
def png(path, w, h, kind, rows, plte=None, trns=None):
    def chunk(k, b): return struct.pack(">I", len(b)) + k + b + struct.pack(">I", zlib.crc32(k + b))
    raw = b"".join(b"\0" + bytes(r) for r in rows)
    d = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, kind, 0, 0, 0))
    if plte: d += chunk(b"PLTE", bytes(plte))
    if trns: d += chunk(b"tRNS", bytes(trns))
    open(path, "wb").write(d + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
out = sys.argv[1]
# arena 40x24: a frame of bricks, an arrow tile and its three mirror images, clear inside
R, G, B, Y = (220, 40, 40, 255), (40, 200, 60, 255), (50, 80, 230, 255), (240, 220, 40, 255)
def brick(x, y): return R if (y % 4 == 3 or (x + (y // 4) * 4) % 8 == 7) else Y
def arrow(x, y): return G if x >= y and y < 6 else B        # not symmetric either way
rows = []
for y in range(24):
    row = []
    for x in range(40):
        cx, cy, px, py = x // 8, y // 8, x % 8, y % 8
        if cy == 0 or cy == 2 or cx == 0 or cx == 4:
            if (cx, cy) == (0, 0): p = arrow(px, py)
            elif (cx, cy) == (4, 0): p = arrow(7 - px, py)
            elif (cx, cy) == (0, 2): p = arrow(px, 7 - py)
            elif (cx, cy) == (4, 2): p = arrow(7 - px, 7 - py)
            else: p = brick(px, py)
        else: p = (0, 0, 0, 0)
        row += p
    rows.append(row)
png(out + "/arena.png", 40, 24, 6, rows)
# a palette picture of two sprite frames, 32x12: index 0 clear; frame 0 a left-pointing wedge of
# colours 1..3 with a single pixel of 4 at its left end; frame 1 a box
plte = [0,0,0, 255,255,255, 255,0,0, 0,255,0, 0,0,255, 255,255,0]
rows = []
for y in range(12):
    row = []
    for x in range(16):
        v = 0
        if x >= abs(y - 6) * 2: v = 1 + (x // 6)
        if (x, y) == (0, 6): v = 4
        row.append(v)
    for x in range(16):
        row.append(5 if x in (0, 15) or y in (0, 11) else (2 if x < 8 else 0))
    rows.append(row)
png(out + "/ship.png", 32, 12, 3, rows, plte, [0])
# an RGB sheet 32x8 without transparency: four squares
rows = [[c for x in range(32) for c in ((255, 0, 255), (0, 255, 255), (128, 128, 128), (255, 0, 255))[x // 8]] for y in range(8)]
png(out + "/squares.png", 32, 8, 2, rows)
w = wave.open(out + "/beep.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(16000)
w.writeframes(b"".join(struct.pack("<hh", int(20000 * math.sin(i * 0.2)), int(20000 * math.sin(i * 0.2))) for i in range(1600))); w.close()
