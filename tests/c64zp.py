#!/usr/bin/env python3
"""make c64zp: tests/programs/floatzp.p8 on a C64 in VICE.

    tests/c64zp.py build/llvm64/p8c

The program fills the zero page with variables, has the floating point library work
(on the C64 that is the BASIC ROM) and counts the variables that changed: none may.
The emulator comparison (make emucmp64) cannot run it, because the reference compiler's
program does not survive it: its list of cells that are free with floating point has
cells in it that the ROM writes to.
"""
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WANT = '0 variables changed'


def main():
    p8c = os.path.abspath(sys.argv[1])
    src = os.path.join(ROOT, 'tests', 'programs', 'floatzp.p8')
    with tempfile.TemporaryDirectory() as work:
        r = subprocess.run([p8c, '-lib', os.path.join(ROOT, 'lib'), '-target', 'c64', '-out', work, src],
                           capture_output=True, text=True)
        if not os.path.isfile(os.path.join(work, 'floatzp.prg')):
            sys.exit('c64zp: floatzp.p8 was not built:\n' + r.stdout + r.stderr)
        leave = None
        for line in open(os.path.join(work, 'floatzp.vice-mon-list')):
            parts = line.split()
            if parts[2:] == ['.p8_sys_startup:cleanup_at_exit']:
                leave = parts[1]
        if leave is None:
            sys.exit('c64zp: no exit routine in the list of labels')
        with open(os.path.join(work, 'mon.txt'), 'w') as f:
            f.write('break %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\n' % leave)
        screen = os.path.join(work, 'screen.bin')
        vice = subprocess.Popen(
            ['x64sc', '-console', '-warp', '-limitcycles', '20000000', '-moncommands', 'mon.txt',
             '-autostartprgmode', '1', '-autostart', 'floatzp.prg'],
            cwd=work, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            env=dict(os.environ, SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy'))
        text = None
        began = time.time()
        while time.time() - began < 60 and vice.poll() is None:
            if os.path.exists(screen) and os.path.getsize(screen) >= 1000:
                codes = open(screen, 'rb').read()[-1000:]
                text = ''.join(chr(96 + (c & 127)) if 1 <= (c & 127) <= 26
                               else chr(c & 127) if 32 <= (c & 127) <= 63 else ' ' for c in codes)
                break
            time.sleep(0.2)
        vice.kill()
        vice.wait()
    if text is None:
        sys.exit('c64 zero page with floats: the program did not reach its end')
    lines = [text[r * 40:r * 40 + 40].rstrip() for r in range(25)]
    lines = [l for l in lines if l]
    if WANT not in lines:
        sys.exit('c64 zero page with floats: FAILED, the program printed\n  ' + '\n  '.join(lines))
    print('c64 zero page with floats: as expected (%s)' % WANT)


if __name__ == '__main__':
    main()
