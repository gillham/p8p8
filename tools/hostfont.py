#!/usr/bin/env python3
"""The font of the host library's text screen (the library's targets/host).

  tools/hostfont.py build   font8x8.txt -o host_font.p8    the module the library imports
  tools/hostfont.py check   font8x8.txt host_font.p8       is that module what build would write?
  tools/hostfont.py missing font8x8.txt                   code points of the pages without a glyph
  tools/hostfont.py chart   font8x8.txt -o page.png [--page cp437] [--scale 4]

The font file has one glyph per block, keyed by its Unicode code point: a line
"U+hhhh  name" and eight rows of 0 and 1.  A page is a character set of 256 codes
(CP437, ISO 8859-15); its glyphs are taken from the file by code point.  What the file
does not have is made here where that can be done without drawing: the box drawing
lines, the block elements and shades by geometry, a letter with an accent from the
letter and the accent, a few signs from others (an upside down question mark).  The
rest is a small frame on the screen and in the list that "missing" prints.

Python 3 and nothing else.
"""

import argparse
import struct
import sys
import unicodedata
import zlib

PLACEHOLDER = ["00000000", "01111110", "01000010", "01000010", "01000010", "01000010", "01111110", "00000000"]
BLANK = ["00000000"] * 8


def read_font(path):
    """{code point: [8 rows of '0'/'1']} of a font file."""
    glyphs = {}
    code = None
    rows = []
    with open(path, encoding="utf-8") as f:
        for number, line in enumerate(f, 1):
            line = line.rstrip("\n")
            if line.startswith("#"):
                continue
            if line.startswith("U+"):
                if code is not None:
                    sys.exit("%s:%d: the glyph before this one has %d rows, not 8" % (path, number, len(rows)))
                try:
                    code = int(line[2:].split()[0], 16)
                except ValueError:
                    sys.exit("%s:%d: not a code point: %s" % (path, number, line))
                if code in glyphs:
                    sys.exit("%s:%d: U+%04X is here twice" % (path, number, code))
                rows = []
                continue
            if not line.strip():
                continue
            if code is None:
                sys.exit("%s:%d: a row without a U+ line before it" % (path, number))
            row = line.strip()
            if len(row) != 8 or row.strip("01"):
                sys.exit("%s:%d: a row is eight of 0 and 1: %s" % (path, number, line))
            rows.append(row)
            if len(rows) == 8:
                glyphs[code] = rows
                code = None
    if code is not None:
        sys.exit("%s: the last glyph has %d rows, not 8" % (path, len(rows)))
    return glyphs


def grid(cells):
    """Rows of '0'/'1' from a set of (row, column)."""
    return ["".join("1" if (r, c) in cells else "0" for c in range(8)) for r in range(8)]


def cells_of(rows):
    return {(r, c) for r in range(8) for c in range(8) if rows[r][c] == "1"}


# ---- box drawing: arms up, right, down, left, each 0 (none), 1 (single) or 2 (double) ----

BOX = {
    0x2500: (0, 1, 0, 1), 0x2502: (1, 0, 1, 0), 0x250C: (0, 1, 1, 0), 0x2510: (0, 0, 1, 1),
    0x2514: (1, 1, 0, 0), 0x2518: (1, 0, 0, 1), 0x251C: (1, 1, 1, 0), 0x2524: (1, 0, 1, 1),
    0x252C: (0, 1, 1, 1), 0x2534: (1, 1, 0, 1), 0x253C: (1, 1, 1, 1),
    0x2550: (0, 2, 0, 2), 0x2551: (2, 0, 2, 0),
    0x2552: (0, 2, 1, 0), 0x2553: (0, 1, 2, 0), 0x2554: (0, 2, 2, 0),
    0x2555: (0, 0, 1, 2), 0x2556: (0, 0, 2, 1), 0x2557: (0, 0, 2, 2),
    0x2558: (1, 2, 0, 0), 0x2559: (2, 1, 0, 0), 0x255A: (2, 2, 0, 0),
    0x255B: (1, 0, 0, 2), 0x255C: (2, 0, 0, 1), 0x255D: (2, 0, 0, 2),
    0x255E: (1, 2, 1, 0), 0x255F: (2, 1, 2, 0), 0x2560: (2, 2, 2, 0),
    0x2561: (1, 0, 1, 2), 0x2562: (2, 0, 2, 1), 0x2563: (2, 0, 2, 2),
    0x2564: (0, 2, 1, 2), 0x2565: (0, 1, 2, 1), 0x2566: (0, 2, 2, 2),
    0x2567: (1, 2, 0, 2), 0x2568: (2, 1, 0, 1), 0x2569: (2, 2, 0, 2),
    0x256A: (1, 2, 1, 2), 0x256B: (2, 1, 2, 1), 0x256C: (2, 2, 2, 2),
    0x2574: (0, 0, 0, 1), 0x2575: (1, 0, 0, 0), 0x2576: (0, 1, 0, 0), 0x2577: (0, 0, 1, 0),
}


def box(up, right, down, left):
    """A single line is two pixels wide in the middle of the cell; a double line is the
    outline of a bar of four, so its corners and crossings come out by themselves."""
    wide = set()
    if up == 2:
        wide |= {(r, c) for r in range(0, 6) for c in range(2, 6)}
    if down == 2:
        wide |= {(r, c) for r in range(2, 8) for c in range(2, 6)}
    if left == 2:
        wide |= {(r, c) for r in range(2, 6) for c in range(0, 6)}
    if right == 2:
        wide |= {(r, c) for r in range(2, 6) for c in range(2, 8)}

    def inside(r, c):
        # (beyond the cell the line goes on into the next one)
        return not (0 <= r < 8 and 0 <= c < 8) or (r, c) in wide

    cells = {(r, c) for (r, c) in wide
             if not all(inside(r + dr, c + dc) for dr in (-1, 0, 1) for dc in (-1, 0, 1))}
    # a single arm goes to the middle, or to the double line when there is one; two
    # single arms across a double line go through it
    through_v = up == 1 and down == 1
    through_h = left == 1 and right == 1
    stop = 2 if wide else 4
    if up == 1:
        cells |= {(r, c) for r in range(0, 8 if through_v else stop + 1) for c in (3, 4)}
    if down == 1:
        cells |= {(r, c) for r in range(0 if through_v else 7 - stop, 8) for c in (3, 4)}
    if left == 1:
        cells |= {(r, c) for c in range(0, 8 if through_h else stop + 1) for r in (3, 4)}
    if right == 1:
        cells |= {(r, c) for c in range(0 if through_h else 7 - stop, 8) for r in (3, 4)}
    return grid(cells)


# ---- block elements ----

def blocks():
    made = {}
    full = {(r, c) for r in range(8) for c in range(8)}
    made[0x2588] = full
    made[0x2580] = {(r, c) for (r, c) in full if r < 4}
    made[0x2584] = {(r, c) for (r, c) in full if r >= 4}
    made[0x258C] = {(r, c) for (r, c) in full if c < 4}
    made[0x2590] = {(r, c) for (r, c) in full if c >= 4}
    for n in range(1, 8):       # lower n eighths, left n eighths
        made[0x2580 + n] = {(r, c) for (r, c) in full if r >= 8 - n}
        made[0x2590 - n] = {(r, c) for (r, c) in full if c < n}
    made[0x2594] = {(r, c) for (r, c) in full if r == 0}
    made[0x2595] = {(r, c) for (r, c) in full if c == 7}
    light = {(r, c) for (r, c) in full if (r % 2 == 0 and c % 4 == 0) or (r % 2 == 1 and c % 4 == 2)}
    made[0x2591] = light
    made[0x2592] = {(r, c) for (r, c) in full if (r + c) % 2 == 0}
    made[0x2593] = full - {(r, c) for (r, c) in full if (r % 2 == 0 and c % 4 == 1) or (r % 2 == 1 and c % 4 == 3)}
    ul = {(r, c) for (r, c) in full if r < 4 and c < 4}
    ur = {(r, c) for (r, c) in full if r < 4 and c >= 4}
    ll = {(r, c) for (r, c) in full if r >= 4 and c < 4}
    lr = {(r, c) for (r, c) in full if r >= 4 and c >= 4}
    for code, parts in ((0x2596, (ll,)), (0x2597, (lr,)), (0x2598, (ul,)), (0x2599, (ul, ll, lr)),
                        (0x259A, (ul, lr)), (0x259B, (ul, ur, ll)), (0x259C, (ul, ur, lr)),
                        (0x259D, (ur,)), (0x259E, (ur, ll)), (0x259F, (ur, ll, lr))):
        made[code] = set().union(*parts)
    made[0x25A0] = {(r, c) for (r, c) in full if 1 <= r <= 6 and 1 <= c <= 6}
    return {code: grid(cells) for code, cells in made.items()}


# ---- letters with accents ----

# (two rows over a small letter, one row over a capital, which is pressed down a row)
ACCENTS = {
    0x0300: (["00110000", "00011000"], "00110000"),
    0x0301: (["00001100", "00011000"], "00001100"),
    0x0302: (["00011000", "00100100"], "00111100"),
    0x0303: (["00110100", "01011000"], "01110110"),
    0x0308: (["01100110", "00000000"], "01100110"),
    0x030A: (["00011000", "00100100"], "00011000"),
    0x030C: (["00100100", "00011000"], "01000010"),
}
CEDILLA = 0x0327


def composed(code, glyphs):
    parts = unicodedata.decomposition(chr(code)).split()
    if len(parts) != 2 or parts[0].startswith("<"):
        return None
    base, mark = int(parts[0], 16), int(parts[1], 16)
    if base not in glyphs:
        return None
    rows = list(glyphs[base])
    if mark == CEDILLA:
        rows[7] = "00011000" if rows[7] == "00000000" else rows[7]
        rows[6] = rows[6][:3] + "11" + rows[6][5:] if chr(base) in "cC" else rows[6]
        return rows
    if mark not in ACCENTS:
        return None
    small, capital = ACCENTS[mark]
    if chr(base).isupper():
        return [capital, rows[0], rows[1], rows[3], rows[4], rows[5], rows[6], rows[7]]
    if chr(base) in "ij":
        rows[0] = "00000000"
    if rows[0] != "00000000" or rows[1] != "00000000":
        return None
    return small + rows[2:]


def derived(code, glyphs):
    """Signs that are other signs turned over."""
    def upside_down(of):
        if of not in glyphs:
            return None
        rows = glyphs[of]
        return ["00000000"] + rows[6::-1]
    if code == 0x00BF:
        return upside_down(ord("?"))
    if code == 0x00A1:
        return upside_down(ord("!"))
    if code == 0x00AB:
        return ["00000000", "00110011", "01100110", "11001100", "01100110", "00110011", "00000000", "00000000"]
    if code == 0x00BB:
        return ["00000000", "11001100", "01100110", "00110011", "01100110", "11001100", "00000000", "00000000"]
    for inverse, of in ((0x25D8, 0x2022), (0x25D9, 0x25CB)):
        if code == inverse and of in glyphs:
            return ["".join("1" if p == "0" else "0" for p in row) for row in glyphs[of]]
    return None


def glyph(code, glyphs, made_blocks):
    """(rows, how): how is 'file', 'made' or 'missing'."""
    if code in glyphs:
        return glyphs[code], "file"
    if code in (0x20, 0xA0, 0):
        return BLANK, "made"
    if code in BOX:
        return box(*BOX[code]), "made"
    if code in made_blocks:
        return made_blocks[code], "made"
    rows = composed(code, glyphs) or derived(code, glyphs)
    if rows:
        return rows, "made"
    return PLACEHOLDER, "missing"


# ---- pages ----

CP437_LOW = ("\u0000☺☻♥♦♣♠•◘○◙♂♀♪♫☼"
             "►◄↕‼¶§▬↨↑↓→←∟↔▲▼")


def page_codes(name):
    """The 256 code points of a page (0 where the page has no character)."""
    if name == "cp437":
        codes = [ord(ch) for ch in CP437_LOW] + list(range(0x20, 0x7F)) + [0x2302]
        return codes + [ord(bytes([b]).decode("cp437")) for b in range(0x80, 0x100)]
    if name == "iso":
        codes = [0] * 0x20 + list(range(0x20, 0x7F)) + [0] * 0x21
        return codes + [ord(bytes([b]).decode("iso8859_15")) for b in range(0xA0, 0x100)]
    sys.exit("no page " + name)


PAGES = ("cp437", "iso")


def page_rows(name, glyphs):
    made_blocks = blocks()
    return [glyph(code, glyphs, made_blocks) for code in page_codes(name)]


def module_text(glyphs, source):
    lines = ["; The glyphs of the host library's text screen: 256 of 8 bytes for each page, a byte a row,",
             "; its highest bit the leftmost pixel.  Written by tools/hostfont.py from " + source + ":",
             "; change that file and run the tool, not this one.",
             "",
             "host_font {",
             "    %option ignore_unused",
             ""]
    for name in PAGES:
        lines.append("    ubyte[2048] %s = [" % name)
        rows = page_rows(name, glyphs)
        for code in range(256):
            values = ", ".join("$%02x" % int(row, 2) for row in rows[code][0])
            lines.append("        %s%s" % (values, "," if code < 255 else ""))
        lines.append("    ]")
        lines.append("")
    lines[-1] = "}"
    return "\n".join(lines) + "\n"


def write_png(path, pixels, width, height):
    """pixels: rows of bytes, one byte a pixel, 0 or 255."""
    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)
    raw = b"".join(b"\0" + bytes(row) for row in pixels)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def chart(glyphs, name, path, scale):
    """The page as 16 rows of 16 glyphs, a pixel of space between them."""
    rows = page_rows(name, glyphs)
    side = 16 * 9 + 1
    image = [[40] * side for _ in range(side)]
    for code in range(256):
        top, left = (code // 16) * 9 + 1, (code % 16) * 9 + 1
        for r in range(8):
            for c in range(8):
                image[top + r][left + c] = 255 if rows[code][0][r][c] == "1" else 0
    big = []
    for row in image:
        wide = [value for value in row for _ in range(scale)]
        big += [wide] * scale
    write_png(path, big, side * scale, side * scale)


def main():
    parser = argparse.ArgumentParser(description="The font of the host library's text screen.")
    commands = parser.add_subparsers(dest="command", required=True)
    build = commands.add_parser("build", help="write the module the library imports")
    build.add_argument("font")
    build.add_argument("-o", "--output", required=True)
    check = commands.add_parser("check", help="is the module what build would write?")
    check.add_argument("font")
    check.add_argument("module")
    missing = commands.add_parser("missing", help="code points of the pages without a glyph")
    missing.add_argument("font")
    picture = commands.add_parser("chart", help="a page as a picture")
    picture.add_argument("font")
    picture.add_argument("-o", "--output", required=True)
    picture.add_argument("--page", default="cp437", choices=PAGES)
    picture.add_argument("--scale", type=int, default=4)
    args = parser.parse_args()
    glyphs = read_font(args.font)
    source = args.font.replace("\\", "/").split("/")[-1]
    if args.command == "build":
        with open(args.output, "w", encoding="utf-8", newline="\n") as f:
            f.write(module_text(glyphs, source))
    elif args.command == "check":
        with open(args.module, encoding="utf-8") as f:
            if f.read() != module_text(glyphs, source):
                sys.exit("%s is not what %s gives: run tools/hostfont.py build" % (args.module, args.font))
    elif args.command == "missing":
        seen = set()
        for name in PAGES:
            codes = page_codes(name)
            for code, (_, how) in zip(codes, page_rows(name, glyphs)):
                if how == "missing" and (code, name) not in seen:
                    seen.add((code, name))
                    try:
                        text = unicodedata.name(chr(code)).lower()
                    except ValueError:
                        text = ""
                    print("U+%04X  %s  (%s, code %d)" % (code, text, name, codes.index(code)))
    else:
        chart(glyphs, args.page, args.output, args.scale)


if __name__ == "__main__":
    main()
