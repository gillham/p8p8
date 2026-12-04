#!/usr/bin/env python3
"""Pictures and sounds for a MEGA65 program built with p8c -target mega65.

  p8m65assets tiles  arena.png  -o arena      # arena.tiles, arena.map, arena.pal
  p8m65assets sheet  ships.png  -o ships      # ships.sheet, ships.pal
  p8m65assets sprite player.png -o player     # player.spr, player.pal
  p8m65assets sample shot.wav   -o shot.raw   # 8 bits, signed, one channel

tiles   The picture is cut into cells of 8 by 8 pixels.  Every different cell is
        a tile (64 bytes, a byte a pixel: what mega65_tiles.load takes); cells
        that are another tile mirrored use it with a flip.  The map is two bytes
        a cell, row after row: the tile's number, low byte first, with $4000
        added for a tile mirrored left to right and $8000 for top to bottom
        (mega65_tiles.FLIP_X and FLIP_Y in the high byte): mega65_tiles.cells
        puts it on the screen.
sheet   The picture as it is, a byte a pixel, row after row: what
        mega65_fb.sheet and sprite take.  At most 255 pixels wide.
sprite  The machine's own sprites in 16 colours.  The picture is cut into
        frames of 16 pixels across and --height rows down (default: the whole
        height), left to right and top to bottom; every frame is 8 bytes a row
        and begins at a multiple of 64 bytes, as mega65_sprites.image wants.
        15 colours and the transparent one.
sample  A WAV file as mega65_audio.sample plays it; --rate changes the samples
        a second.  The rate is printed: the program has to give it.

Colours.  A pixel that is transparent in the picture becomes 0, which the
machine does not draw.  The other colours are numbered from --first (32 when
it is not given; a sprite's are 1 to 15): for a picture with a palette in
the palette's order, colour k being --first + k, otherwise as they are first
met going through the rows.  --transparent K makes the palette's colour K the
transparent one for a picture that does not say so itself.  The .pal file is
three bytes a colour (red, green, blue) from --first on, as
mega65_palette.load(first, count, table) takes.  A sprite's has 16, from its
colour 0 on (sprite n shows colours n * 16 to n * 16 + 15); in a sprite the
palette's colour 0 is the one that is not drawn.

A file gets into a program with %asmbinary, or onto the SD card to be loaded
with mega65_files.load.  Only Python 3 is needed.
"""
import argparse
import struct
import sys
import wave
import zlib


def fail(message):
    sys.exit("p8m65assets: " + message)


# ---- reading a PNG ----

def read_png(path):
    """-> (width, height, rows, palette): rows of pixels, each a palette number when
    palette is a list of (r, g, b, a), else an (r, g, b, a) tuple."""
    try:
        data = open(path, "rb").read()
    except OSError:
        fail("cannot read " + path)
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail(path + " is not a PNG file")
    pos = 8
    header = None
    plte = b""
    trns = None
    packed = b""
    while pos + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"PLTE":
            plte = body
        elif kind == b"tRNS":
            trns = body
        elif kind == b"IDAT":
            packed += body
        elif kind == b"IEND":
            break
    if header is None:
        fail(path + " has no header")
    width, height, depth, kind, _, _, interlace = header
    if interlace:
        fail(path + " is interlaced: save it without interlacing")
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(kind)
    if channels is None:
        fail(path + ": a kind of PNG this tool does not know")
    raw = zlib.decompress(packed)
    line = (width * channels * depth + 7) // 8
    step = max(1, channels * depth // 8)
    previous = bytearray(line)
    lines = []
    at = 0
    for _ in range(height):
        f = raw[at]
        cur = bytearray(raw[at + 1:at + 1 + line])
        at += 1 + line
        if f == 1:
            for i in range(step, line):
                cur[i] = (cur[i] + cur[i - step]) & 255
        elif f == 2:
            for i in range(line):
                cur[i] = (cur[i] + previous[i]) & 255
        elif f == 3:
            for i in range(line):
                left = cur[i - step] if i >= step else 0
                cur[i] = (cur[i] + (left + previous[i]) // 2) & 255
        elif f == 4:
            for i in range(line):
                a = cur[i - step] if i >= step else 0
                b = previous[i]
                c = previous[i - step] if i >= step else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                cur[i] = (cur[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        elif f != 0:
            fail(path + " is damaged")
        lines.append(cur)
        previous = cur

    def values(row):
        # the samples of a row, each scaled to 8 bits except a palette's numbers
        if depth == 8:
            return list(row)
        if depth == 16:
            return list(row[0::2])
        out = []
        top = (1 << depth) - 1
        for i in range(width * channels):
            v = (row[i * depth // 8] >> (8 - depth - (i * depth) % 8)) & top
            out.append(v if kind == 3 else v * 255 // top)
        return out

    palette = None
    rows = []
    if kind == 3:
        palette = []
        for i in range(len(plte) // 3):
            alpha = trns[i] if trns is not None and i < len(trns) else 255
            palette.append((plte[i * 3], plte[i * 3 + 1], plte[i * 3 + 2], alpha))
        for row in lines:
            rows.append(values(row)[:width])
    else:
        clear = None
        if trns is not None and kind == 0 and len(trns) >= 2:
            clear = (trns[1],) * 3 if depth <= 8 else (trns[0],) * 3
            if depth < 8:
                clear = (trns[1] * 255 // ((1 << depth) - 1),) * 3
        if trns is not None and kind == 2 and len(trns) >= 6:
            clear = (trns[1], trns[3], trns[5]) if depth == 8 else (trns[0], trns[2], trns[4])
        for row in lines:
            v = values(row)
            out = []
            for x in range(width):
                p = v[x * channels:(x + 1) * channels]
                if kind == 0:
                    rgb, alpha = (p[0], p[0], p[0]), 255
                elif kind == 4:
                    rgb, alpha = (p[0], p[0], p[0]), p[1]
                elif kind == 2:
                    rgb, alpha = tuple(p), 255
                else:
                    rgb, alpha = tuple(p[:3]), p[3]
                if rgb == clear:
                    alpha = 0
                out.append(rgb + (alpha,))
            rows.append(out)
    return width, height, rows, palette


def numbered(path, first, transparent, most, first_plain=None):
    """A picture as rows of the machine's colour numbers (0: transparent), and the
    colours from `first` on as a list of (r, g, b).  `most`: the highest number allowed."""
    width, height, rows, palette = read_png(path)
    colours = []
    if palette is not None:
        used = set()
        out = []
        for row in rows:
            line = []
            for p in row:
                if p >= len(palette):
                    fail("%s uses colour %d, which its palette does not have" % (path, p))
                if p == transparent or palette[p][3] < 128:
                    line.append(0)
                else:
                    used.add(p)
                    line.append(first + p)
            out.append(line)
        count = max(used) + 1 if used else 0
        colours = [palette[i][:3] for i in range(count)]
    else:
        if transparent is not None:
            fail("--transparent is for a picture with a palette; %s has none" % path)
        if first_plain is not None:
            first = first_plain
        seen = {}
        out = []
        for row in rows:
            line = []
            for p in row:
                if p[3] < 128:
                    line.append(0)
                    continue
                if p[:3] not in seen:
                    seen[p[:3]] = first + len(colours)
                    colours.append(p[:3])
                line.append(seen[p[:3]])
            out.append(line)
    if colours and first + len(colours) - 1 > most:
        fail("%s: its colours would be %d to %d, and %d is the highest there is here"
             % (path, first, first + len(colours) - 1, most))
    return width, height, out, colours


def write(path, data, what):
    try:
        open(path, "wb").write(bytes(data))
    except OSError:
        fail("cannot write " + path)
    print("%s: %d bytes, %s" % (path, len(data), what))


def write_palette(prefix, first, colours):
    data = bytearray()
    for c in colours:
        data += bytes(c)
    write(prefix + ".pal", data, "%d colours from %d on" % (len(colours), first))


# ---- the four conversions ----

def tiles(args):
    first = 32 if args.first is None else args.first
    # (255 is not a colour in a tile: it shows the cell's own colour)
    width, height, rows, colours = numbered(args.picture, first, args.transparent, 254)
    if width % 8 or height % 8:
        fail("%s is %d by %d pixels: tiles want multiples of 8" % (args.picture, width, height))
    known = {}
    pixels = bytearray()
    cells = bytearray()
    for cy in range(height // 8):
        for cx in range(width // 8):
            cell = [rows[cy * 8 + y][cx * 8:cx * 8 + 8] for y in range(8)]
            plain = bytes(v for line in cell for v in line)
            entry = known.get(plain)
            if entry is None:
                number = len(pixels) // 64
                if number >= args.most:
                    fail("%s has more than %d different tiles" % (args.picture, args.most))
                pixels += plain
                known[plain] = number
                if not args.no_flips:
                    # the cells that this tile shows when it is flipped (the plain one wins)
                    for flip in (0x4000, 0x8000, 0xc000):
                        turned = cell
                        if flip & 0x4000:
                            turned = [line[::-1] for line in turned]
                        if flip & 0x8000:
                            turned = turned[::-1]
                        known.setdefault(bytes(v for line in turned for v in line), number | flip)
                entry = number
            cells += struct.pack("<H", entry + (args.base & 0xfff if entry < 0x4000 else args.base))
    write(args.output + ".tiles", pixels, "%d tiles" % (len(pixels) // 64))
    write(args.output + ".map", cells, "%d by %d cells" % (width // 8, height // 8))
    write_palette(args.output, first, colours)


def sheet(args):
    first = 32 if args.first is None else args.first
    width, height, rows, colours = numbered(args.picture, first, args.transparent, 255)
    if width > 255:
        fail("%s is %d pixels wide: a sheet's rows are at most 255 bytes" % (args.picture, width))
    if width * height > 65536:
        fail("%s is %d bytes: a sheet has to fit in 64 KB" % (args.picture, width * height))
    data = bytearray(v for row in rows for v in row)
    write(args.output + ".sheet", data, "%d by %d pixels, %d bytes a row" % (width, height, width))
    write_palette(args.output, first, colours)


def sprite(args):
    first = 0 if args.first is None else args.first
    if first != 0:
        fail("a sprite's colours are its own 0 to 15: --first does not apply")
    # with a palette: its colours 0 to 15 as they are, 0 being the one that is not
    # drawn; without: the colours get 1 to 15 as they are met
    width, height, rows, colours = numbered(args.picture, 0, args.transparent, 15, first_plain=1)
    if read_png(args.picture)[3] is None:
        colours = [(0, 0, 0)] + colours
    tall = args.height or height
    if width % 16 or height % tall:
        fail("%s is %d by %d pixels: frames are 16 across and %d down" % (args.picture, width, height, tall))
    if tall > 255:
        fail("a sprite is at most 255 rows")
    colours = (colours + [(0, 0, 0)] * 16)[:16]
    size = (tall * 8 + 63) // 64 * 64
    data = bytearray()
    frames = 0
    for fy in range(height // tall):
        for fx in range(width // 16):
            frame = bytearray()
            for y in range(tall):
                line = rows[fy * tall + y][fx * 16:fx * 16 + 16]
                for i in range(0, 16, 2):
                    frame.append((line[i] << 4) | line[i + 1])
            data += frame + bytes(size - len(frame))
            frames += 1
    write(args.output + ".spr", data, "%d frames of 16 by %d, %d bytes each" % (frames, tall, size))
    write_palette(args.output, 0, colours)


def sample(args):
    try:
        w = wave.open(args.sound, "rb")
    except (OSError, wave.Error, EOFError):
        fail(args.sound + " is not a WAV file that can be read")
    channels, bytes_each, rate, count = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    raw = w.readframes(count)
    w.close()
    if bytes_each not in (1, 2, 3, 4):
        fail(args.sound + ": samples of a size this tool does not know")
    mono = []
    frame = channels * bytes_each
    for i in range(0, len(raw) - frame + 1, frame):
        total = 0
        for c in range(channels):
            part = raw[i + c * bytes_each:i + (c + 1) * bytes_each]
            if bytes_each == 1:
                total += (part[0] - 128) * 256          # (8 bits are unsigned in a WAV)
            else:
                total += int.from_bytes(part[-2:], "little", signed=True)
        mono.append(total / channels)
    out_rate = args.rate or rate
    if out_rate != rate:
        # each new sample is the mean of the old ones it covers (going down), or the
        # one before it (going up)
        new = []
        n = max(1, len(mono) * out_rate // rate)
        for i in range(n):
            a = i * rate // out_rate
            b = max(a + 1, (i + 1) * rate // out_rate)
            part = mono[a:b] or mono[-1:]
            new.append(sum(part) / len(part))
        mono = new
    data = bytearray()
    for v in mono:
        v = int(round(v / 256))
        data.append(max(-128, min(127, v)) & 255)
    if len(data) > 65535:
        fail("%s would be %d bytes: one sample is at most 65535 (a lower --rate, or cut it)"
             % (args.sound, len(data)))
    write(args.output, data, "%d samples a second, %.2f seconds" % (out_rate, len(data) / out_rate))


def main():
    parser = argparse.ArgumentParser(prog="p8m65assets", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)

    def picture(name, help_text):
        p = sub.add_parser(name, help=help_text)
        p.add_argument("picture", help="a PNG file")
        p.add_argument("-o", "--output", required=True, help="the name the files get, without an ending")
        p.add_argument("--first", type=int, help="the colour number the picture's first colour gets")
        p.add_argument("--transparent", type=int, metavar="K",
                       help="the palette's colour K is the transparent one")
        return p

    p = picture("tiles", "a picture as tiles of 8 by 8, a map and a palette")
    p.add_argument("--no-flips", action="store_true", help="a mirrored cell is a tile of its own")
    p.add_argument("--base", type=int, default=0, help="the number of the first tile (default 0)")
    p.add_argument("--most", type=int, default=4096, help="stop when there are more tiles than this")
    p.set_defaults(run=tiles)
    p = picture("sheet", "a picture as a sheet for mega65_fb")
    p.set_defaults(run=sheet)
    p = picture("sprite", "a picture as frames of a 16 colour sprite")
    p.add_argument("--height", type=int, help="the rows of one frame (default: the picture's height)")
    p.set_defaults(run=sprite)
    p = sub.add_parser("sample", help="a WAV file as 8 bit samples")
    p.add_argument("sound", help="a WAV file")
    p.add_argument("-o", "--output", required=True, help="the file to write")
    p.add_argument("--rate", type=int, help="samples a second of the result (default: the file's)")
    p.set_defaults(run=sample)
    args = parser.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
