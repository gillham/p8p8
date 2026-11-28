#!/usr/bin/env python3
"""Runs a program for the NES (p8c -target nes) in nes_py, without a window, and
prints what it printed.

    python3 tests/nesrun.py prog.nes [--frames N] [--screen shot.ppm] [--pad 30:a,40:,50:start]

It needs the nes_py package (pip install nes-py) in the Python that runs it;
tests/nesrun.sh takes that Python from NES_PYTHON.

nes_py shows the machine's 2 KB of RAM and its screen, not the PPU's memory.  So
the library has a way of its own for this: before the program's first instruction
the runner puts "P8P8" at $0122, and the library's startup code then copies every
character that is printed into a ring of 32 at $0102: $0100 counts what the program
has put there, and the runner writes to $0101 how far it has read, after every
frame.  $0123 becomes $a5 when the program has ended, $0124 is its exit code.  --frames is the limit (3600: a minute of the
machine's time); the exit status is the program's exit code, or 124 when the limit
was reached.  --pad says what is held on the first controller from which frame on:
names of buttons joined by +, or nothing (a, b, select, start, up, down, left, right).
"""
import sys


BUTTONS = {"a": 1, "b": 2, "select": 4, "start": 8, "up": 16, "down": 32, "left": 64, "right": 128}


def main():
    args = sys.argv[1:]
    frames = 3600
    screen = None
    rom = None
    pad = {}
    while args:
        arg = args.pop(0)
        if arg == "--frames":
            frames = int(args.pop(0))
        elif arg == "--pad":
            for step in filter(None, args.pop(0).split(",")):
                frame, _, names = step.partition(":")
                pad[int(frame)] = sum(BUTTONS[n] for n in names.split("+") if n)
        elif arg == "--screen":
            screen = args.pop(0)
        else:
            rom = arg
    if rom is None:
        sys.exit(__doc__)
    from nes_py import NESEnv
    env = NESEnv(rom)
    env.reset()
    ram = env.ram
    for at, byte in enumerate(b"P8P8"):
        ram[0x122 + at] = byte
    out = sys.stdout.buffer
    status = 124
    tail = 0
    held = 0
    for frame in range(frames):
        held = pad.get(frame, held)
        env.step(held)
        head = int(ram[0x100])
        if head != tail:
            while tail != head:
                byte = int(ram[0x102 + (tail & 31)])
                tail = (tail + 1) & 255
                if byte == 13:
                    byte = 10
                if byte == 10 or 32 <= byte < 127:
                    out.write(bytes([byte]))
            ram[0x101] = tail
        elif ram[0x123] == 0xa5:
            status = int(ram[0x124])
            break
    out.flush()
    if screen:
        picture = env.screen
        with open(screen, "wb") as f:
            f.write(b"P6 %d %d 255\n" % (picture.shape[1], picture.shape[0]))
            f.write(picture.tobytes())
    env.close()
    sys.exit(status)


main()
