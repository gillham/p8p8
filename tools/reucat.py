#!/usr/bin/env python3
"""What is in an REU image that p8p8's programs used?

reucat.py IMAGE                     the catalog: who has what
reucat.py IMAGE NAME [-o FILE]      a region's bytes (the ones in use; --all: the whole region),
                                    to FILE or to standard output

IMAGE is the REU's memory as a file: VICE's (-reuimage, written when the emulator ends
with -reuimagerw), or what a C64 Ultimate saves.  The catalog is the one the library's
xmem module keeps (lib/docs/xmem.md): at $080000 of the image or at 0.
"""
import sys

HEADER_AT = 0x10
ENTRIES_AT = 0x40
ENTRY_SIZE = 32
SLOTS = 126
KINDS = {1: 'scratch', 2: 'kept', 3: 'overlays'}


def checksum(data):
    return (0xa55a + sum(data)) & 0xffff


def word(data, at):
    return data[at] | (data[at + 1] << 8)


def three(data, at):
    return data[at] | (data[at + 1] << 8) | (data[at + 2] << 16)


def catalog(image):
    """(base, floor, entries) of the image's catalog, or None."""
    for base in (0x080000, 0):
        header = image[base + HEADER_AT:base + HEADER_AT + 16]
        if len(header) < 16 or header[:5] != b'P8XM\x01':
            continue
        if word(header, 14) != checksum(header[:14]) or header[5] != base >> 16:
            continue
        entries = []
        for slot in range(SLOTS):
            at = base + ENTRIES_AT + slot * ENTRY_SIZE
            entry = image[at:at + ENTRY_SIZE]
            if len(entry) < ENTRY_SIZE or entry[12] == 0:
                continue
            if word(entry, 30) != checksum(entry[:30]):
                continue
            # (as the C64 has them: a program's small letters are these bytes)
            name = entry[:12].split(b'\0')[0].decode('latin-1').lower()
            entries.append(dict(slot=slot, name=name, kind=entry[12], address=three(entry, 13),
                                size=three(entry, 16), used=three(entry, 19), id=word(entry, 22)))
        return base, three(header, 6), entries
    return None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('-')]
    whole = '--all' in sys.argv
    out = None
    if '-o' in sys.argv:
        out = sys.argv[sys.argv.index('-o') + 1]
        args.remove(out)
    if not args:
        sys.exit(__doc__.strip())
    image = open(args[0], 'rb').read()
    found = catalog(image)
    if found is None:
        sys.exit('no catalog in this image (%d KB)' % (len(image) // 1024))
    base, floor, entries = found
    if len(args) == 1:
        print('REU image of %d KB; the area starts at $%06x; kept regions from $%06x up'
              % (len(image) // 1024, base, floor))
        print('%-12s %-8s %-8s %9s %9s %6s' % ('name', 'kind', 'address', 'size', 'used', 'id'))
        for e in sorted(entries, key=lambda e: e['address']):
            print('%-12s %-8s $%06x %9d %9d %6d' % (e['name'], KINDS.get(e['kind'], '?'), e['address'],
                                                  e['size'], e['used'], e['id']))
        return
    wanted = [e for e in entries if e['name'] == args[1].lower()]
    if not wanted:
        sys.exit('no region "%s" in this image' % args[1])
    e = wanted[0]
    count = e['size'] if whole else e['used']
    data = image[e['address']:e['address'] + count]
    if out:
        with open(out, 'wb') as f:
            f.write(data)
        print('%s: %d bytes' % (out, len(data)))
    else:
        sys.stdout.buffer.write(data)


if __name__ == '__main__':
    main()
