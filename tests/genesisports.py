#!/usr/bin/env python3
"""make genesisports: no "clr" on a chip's register in a Genesis program.

    tests/genesisports.py build/llvm64/p8c

The 68000's clr reads its operand before it writes it.  The Genesis' picture chip stops
the machine for good when its data port is read while it is set up for writing: a real
machine, an FPGA one and BlastEm do that, MAME and most emulators do not, so the
comparison suites cannot see it.  This builds programs that write zeros to the chips in
every way the language has, and the library's text and tile routines with them, and
looks at the ROMs for a clr with an absolute address of a chip ($a0xxxx, $a1xxxx,
$c0xxxx) as its operand.  (A clr through an address register it cannot judge: the
library's own are checked by hand, see lib/targets/genesis.)
"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROGRAM = '''%import textio
main {
    &uword DATA = $c00000
    &ubyte PSG = $c00011
    sub start() {
        ^^uword p = $c00000
        txt.clear_screen()
        repeat 30
            txt.print("a line\\n")
        @($c00011) = 0
        DATA = 0
        PSG = 0
        p^^ = 0
        pokew($c00000, 0)
        poke($a11100, 0)
        pokew($c00004, 0)
        txt.print("done")
    }
}
'''


def chip_clears(rom):
    found = []
    for at in range(0, len(rom) - 6, 2):
        word = (rom[at] << 8) | rom[at + 1]
        if word in (0x4239, 0x4279, 0x42b9):            # clr.b / clr.w / clr.l with a long address
            address = int.from_bytes(rom[at + 2:at + 6], 'big') & 0xffffff
            if 0xa00000 <= address <= 0xa1ffff or 0xc00000 <= address <= 0xc0001f:
                found.append((at, address))
    return found


def main():
    p8c = os.path.abspath(sys.argv[1])
    sources = sorted(os.path.join(ROOT, 'tests', 'genesis', f)
                     for f in os.listdir(os.path.join(ROOT, 'tests', 'genesis')) if f.endswith('.p8'))
    bad = 0
    built = 0
    with tempfile.TemporaryDirectory() as work:
        own = os.path.join(work, 'ports.p8')
        with open(own, 'w') as f:
            f.write(PROGRAM)
        for src in [own] + sources:
            name = os.path.basename(src)[:-3]
            r = subprocess.run([p8c, '-lib', os.path.join(ROOT, 'lib'), '-target', 'genesis', '-out', work, src],
                               capture_output=True, text=True)
            rom = os.path.join(work, name + '.gen')
            if not os.path.isfile(rom):
                if src == own:
                    sys.exit('genesisports: the program was not built:\n' + r.stdout + r.stderr)
                continue                # (no vasm or vlink: nothing to look at)
            built += 1
            for at, address in chip_clears(open(rom, 'rb').read()):
                print('genesisports: %s.gen has a clr of $%06x at $%06x' % (name, address, at))
                bad += 1
    print('Genesis chip registers: %d programs, %d clr instructions on a register' % (built, bad))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
