#!/usr/bin/env python3
"""Pictures and sounds for a Picocomputer 6502 program built with p8c -target rp6502.

  p8rpassets bitmap title.png  -o title --bpp 4     # title.bin, title.pal
  p8rpassets tiles  arena.png  -o arena --bpp 4     # arena.tiles, arena.map, arena.pal
  p8rpassets sprite ship.png   -o ship  --size 16   # ship.spr, ship.pal
  p8rpassets sample shot.wav   -o shot.raw          # 8 bits, one channel

bitmap  The picture as rp6502_vga.bitmap shows it: row after row from the top,
        --bpp bits a pixel (1, 2, 4 or 8; 4 when it is not given), the leftmost
        pixel in a byte's highest bits, every row from a new byte.
tiles   The picture is cut into cells of --size by --size pixels (8 or 16; 8
        when it is not given).  Every different cell is a tile, stored like a
        bitmap of that size, one after another; the map is a byte a cell, row
        after row, the tile's number: what rp6502_vga.tiles takes.  At most 256
        different tiles.
sprite  The picture is cut into frames of --size by --size pixels (8, 16, 32 or
        64; 16 when it is not given), left to right and top to bottom, each
        stored like a tile: the pictures of rp6502_vga.sprites.  The first
        frame is at 0 of the file, the next --size * --size * bpp / 8 bytes on.
sample  A WAV file as rp6502_sound.pcm_write takes it for pcm_open(rate, 8, 1):
        a byte a sample, 0 to 255 with silence at 128.  --rate changes the
        samples a second.  The rate is printed: the program has to give it.

Colours.  A pixel that is transparent in the picture becomes 0, which the
machine does not draw on a plane above the back one, nor in a sprite.  The
other colours are numbered from 1: for a picture with a palette in the
palette's order (its colour k being k + 1; --keep takes the palette as it is,
its colour 0 being the machine's 0), otherwise as they are first met going
through the rows.  --transparent K makes the palette's colour K the transparent
one for a picture that does not say so itself.  The .pal file is what the
machine takes as a palette: two bytes a colour (5 bits each of red, green and
blue, and the bit for "opaque"), low byte first, from colour 0 on, as many as
--bpp bits number; colour 0 is transparent black.

A file gets into a program with -asset: "-asset title=title.bin" to open it as
ROM:title (rp6502_xram.load), or "-asset '$10000=title.bin'" to have the
machine put it into its extended memory before the program starts.  Only
Python 3 is needed.
"""
import argparse
import struct
import sys
import wave
import zlib


def fail(message):
    sys.exit("p8rpassets: " + message)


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



def colour16(c):
    """red, green and blue of 8 bits as the machine's colour, opaque"""
    return ((c[2] >> 3) << 11) | ((c[1] >> 3) << 6) | 0x20 | (c[0] >> 3)


def write_palette(prefix, bpp, colours):
    data = bytearray(2)                         # colour 0: transparent black
    for c in colours:
        data += struct.pack("<H", colour16(c))
    while len(data) < 2 * (1 << bpp):
        data += bytes(2)
    write(prefix + ".pal", data, "%d colours of %d, colour 0 transparent" % (len(colours) + 1, 1 << bpp))


def picture(args):
    """-> width, height, rows of colour numbers (0: transparent), the colours from 1 on"""
    if args.bpp not in (1, 2, 4, 8):
        fail("--bpp is 1, 2, 4 or 8")
    most = (1 << args.bpp) - 1
    first = 0 if args.keep else 1
    width, height, rows, colours = numbered(args.picture, first, args.transparent, most, 1)
    if args.keep and colours:
        colours = colours[1:]                   # (its colour 0 is the machine's 0)
    return width, height, rows, colours


def packed(rows, x, y, width, height, bpp):
    """a rectangle of the picture: rows of bytes, the leftmost pixel in the highest bits"""
    data = bytearray()
    each = 8 // bpp
    for row in rows[y:y + height]:
        line = row[x:x + width]
        for i in range(0, width, each):
            value = 0
            for k in range(each):
                value <<= bpp
                if i + k < len(line):
                    value |= line[i + k]
            data.append(value)
    return bytes(data)


# ---- the four conversions ----

def bitmap(args):
    width, height, rows, colours = picture(args)
    data = packed(rows, 0, 0, width, height, args.bpp)
    write(args.output + ".bin", data, "%d by %d pixels, %d bits each, %d bytes a row"
          % (width, height, args.bpp, len(data) // height))
    write_palette(args.output, args.bpp, colours)


def tiles(args):
    if args.size not in (8, 16):
        fail("--size of tiles is 8 or 16")
    width, height, rows, colours = picture(args)
    if width % args.size or height % args.size:
        fail("%s is %d by %d pixels: not a whole number of tiles of %d"
             % (args.picture, width, height, args.size))
    known = {}
    images = bytearray()
    cells = bytearray()
    for y in range(0, height, args.size):
        for x in range(0, width, args.size):
            tile = packed(rows, x, y, args.size, args.size, args.bpp)
            if tile not in known:
                if len(known) == 256:
                    fail("%s has more than 256 different tiles" % args.picture)
                known[tile] = len(known)
                images += tile
            cells.append(known[tile])
    write(args.output + ".tiles", images, "%d tiles of %d by %d, %d bytes each"
          % (len(known), args.size, args.size, len(images) // max(1, len(known))))
    write(args.output + ".map", cells, "%d by %d tiles" % (width // args.size, height // args.size))
    write_palette(args.output, args.bpp, colours)


def sprite(args):
    if args.size not in (8, 16, 32, 64):
        fail("--size of sprites is 8, 16, 32 or 64")
    width, height, rows, colours = picture(args)
    if width % args.size or height % args.size:
        fail("%s is %d by %d pixels: not a whole number of frames of %d"
             % (args.picture, width, height, args.size))
    data = bytearray()
    frames = 0
    for y in range(0, height, args.size):
        for x in range(0, width, args.size):
            data += packed(rows, x, y, args.size, args.size, args.bpp)
            frames += 1
    write(args.output + ".spr", data, "%d frames of %d by %d, %d bytes each"
          % (frames, args.size, args.size, len(data) // frames))
    write_palette(args.output, args.bpp, colours)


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
        v = int(round(v / 256)) + 128               # (0 to 255, silence at 128)
        data.append(max(0, min(255, v)))
    write(args.output, data, "%d samples a second, %.2f seconds" % (out_rate, len(data) / out_rate))



def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="what", required=True)
    for name, action, default_size in (("bitmap", bitmap, None), ("tiles", tiles, 8), ("sprite", sprite, 16)):
        p = sub.add_parser(name)
        p.add_argument("picture", help="a PNG file")
        p.add_argument("-o", "--output", required=True, help="the files' name without an extension")
        p.add_argument("--bpp", type=int, default=4, help="bits a pixel: 1, 2, 4 or 8 (default 4)")
        p.add_argument("--transparent", type=int, metavar="K", help="the palette's colour that is not drawn")
        p.add_argument("--keep", action="store_true", help="the picture's palette as it is: its colour 0 is colour 0")
        if default_size:
            p.add_argument("--size", type=int, default=default_size, help="pixels each way (default %d)" % default_size)
        p.set_defaults(action=action)
    p = sub.add_parser("sample")
    p.add_argument("sound", help="a WAV file")
    p.add_argument("-o", "--output", required=True, help="the file to write")
    p.add_argument("--rate", type=int, help="samples a second (default: the file's)")
    p.set_defaults(action=sample)
    args = ap.parse_args()
    args.action(args)


if __name__ == "__main__":
    main()
