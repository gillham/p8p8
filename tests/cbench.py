#!/usr/bin/env python3
"""make cbench: how fast is the 6502 code, against the reference compiler and a C compiler?

    tests/cbench.py build/llvm64/p8c [benchmark ...]

The benchmarks are those of C-Bench-64 (https://thred.github.io/c-bench-64/) that
upstream has in Prog8 (.prog8-reference/benchmark-c): crc8, crc16, crc32, pow, sieve,
sieve_bit.  Each is built for the C64

  * by p8c (its own code generator),
  * by prog8c-llvm (upstream's code generator), where it is in the path,
  * by Oscar64 from the C original, for speed (-O3) and for size, where OSCAR64 names
    the compiler and CBENCH_SRC the directory benchmarks/src of a checkout of
    C-Bench-64 (neither is part of this repository),

and run in VICE (x64sc), which counts the cycles: every program sets the clock of
the second CIA to zero before the benchmark and reads it after, and the monitor notes
the cycle of both (the clock itself has only tenths of a second).  So all programs are
measured the same way, whatever compiled them.

The Prog8 sources are upstream's with another main block, which does things in the
order of the C program's main.c: the name is printed before the clock starts and the
result is checked after it has been read.

Nothing here is a test that fails on a slow program: it prints a table.  It does fail
when a program of p8c's does not print [OK].
"""
import os
import re
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BENCHMARKS = ['crc8', 'crc16', 'crc32', 'pow', 'sieve', 'sieve_bit']
PAL_HZ = 985248
LIMIT = 150000000       # cycles after which VICE gives up: 150 seconds of the machine

MAIN = '''main {
    sub start() {
        txt.lowercase()
        txt.print("calibrating frequency: ")
        cia.tod_init(0)
        txt.print_ub(cia.tod_freq())
        txt.print(" hz\\n\\n")
        test.benchmark_name()
        cia.tod_reset()
        test.benchmark()
        uword t = cia.tod_get10()
        txt.nl()
        void test.benchmark_check()
        txt.print("\\ntotal time: ")
        txt.print_uw(t / 10)
        txt.chrout('.')
        txt.print_uw(t % 10)
        txt.print(" s\\n")
        cia.tod_init(0)
        repeat {}
    }
}
'''


def prog8_source(name, work):
    """Upstream's benchmark with the main block above."""
    src = os.path.join(ROOT, '.prog8-reference', 'benchmark-c')
    text = open(os.path.join(src, name + '.p8'), encoding='utf-8').read()
    m = re.search(r'^main \{.*?^\}\n', text, re.S | re.M)
    if not m:
        raise SystemExit('cbench: no main block in %s.p8' % name)
    text = text[:m.start()] + MAIN + text[m.end():]
    os.makedirs(work, exist_ok=True)
    path = os.path.join(work, name + '.p8')
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    shutil.copy(os.path.join(src, 'ciatimer.p8'), work)
    return path


def run(cmd, cwd):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, errors='replace')
    return r.returncode == 0, r.stdout + r.stderr


def screen_text(codes):
    out = []
    for i, c in enumerate(codes):
        if i and i % 40 == 0:
            out.append('\n')
        c &= 0x7f
        if 1 <= c <= 26:
            out.append(chr(96 + c))
        elif c == 27:
            out.append('[')
        elif c == 29:
            out.append(']')
        elif 32 <= c <= 63:
            out.append(chr(c))
        elif 65 <= c <= 90:
            out.append(chr(c))
        else:
            out.append(' ')
    return ''.join(out)


def measure(prg):
    """Runs a program in VICE.  Returns (cycles of the benchmark, the screen) or
    (None, why not)."""
    work = os.path.dirname(prg)
    log = os.path.join(work, 'mon.log')
    if os.path.exists(log):
        os.remove(log)
    with open(os.path.join(work, 'mon.txt'), 'w') as f:
        # the tenths of the clock: written last when it is set, read last when it is read
        f.write('trace store dd08\ncommand 1 "m 0400 07e7"\ntrace load dd08\n')
    env = dict(os.environ, SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy')
    vice = subprocess.Popen(
        ['x64sc', '-console', '-warp', '-limitcycles', str(LIMIT), '-moncommands', 'mon.txt',
         '-monlog', '-monlogname', 'mon.log', '-autostartprgmode', '1',
         '-autostart', os.path.basename(prg)],
        cwd=work, env=env, stdin=subprocess.DEVNULL,
        stdout=open(os.path.join(work, 'vice.log'), 'w'), stderr=subprocess.STDOUT)
    result = None
    try:
        while True:
            done = vice.poll() is not None
            result = parse(log)
            if result is not None or done:
                break
            time.sleep(0.2)
    finally:
        if vice.poll() is None:
            vice.kill()
        vice.wait()
    if result is None:
        return None, 'the program did not finish (see %s)' % os.path.relpath(log, ROOT)
    return result


def parse(log):
    """The monitor's log so far: the cycles between the last time the clock was set
    and the first time it was read, and the screen at the time it is set again after
    that (which every program does when it is done).  None while that is not there."""
    try:
        lines = open(log, errors='replace').read().split('\n')
    except OSError:
        return None
    events = []         # (kind, cycle, the index of its line)
    for i, line in enumerate(lines):
        m = re.match(r'#\d+ \(Trace\s+(store|load) dd08\)', line)
        if m and i + 1 < len(lines):
            c = re.search(r'(\d+)\s*$', lines[i + 1])
            if c and lines[i + 1].startswith('.C:'):
                events.append((m.group(1), int(c.group(1)), i))
    loads = [n for n, e in enumerate(events) if e[0] == 'load']
    if not loads or loads[0] == 0:
        return None
    first = loads[0]
    after = [e for e in events[first + 1:] if e[0] == 'store']
    if not after:
        return None
    codes = []
    for line in lines[after[0][2]:]:
        m = re.match(r'>C:[0-9a-f]{4}\s+((?:[0-9a-f]{2}\s)+)', line)
        if m:
            codes.extend(int(b, 16) for b in m.group(1).split())
        if len(codes) >= 1000:
            break
    if len(codes) < 1000:
        return None
    return events[first][1] - events[first - 1][1], screen_text(codes[:1000])


def main():
    p8c = os.path.abspath(sys.argv[1])
    names = sys.argv[2:] or BENCHMARKS
    base = os.path.join(ROOT, 'build', 'cbench')
    lib = os.path.join(ROOT, 'lib')
    oscar = os.environ.get('OSCAR64')
    csrc = os.environ.get('CBENCH_SRC')
    have_ref = shutil.which('prog8c-llvm') is not None
    have_oscar = bool(oscar and csrc and os.path.isfile(os.path.join(csrc, 'main.c')))
    if not shutil.which('x64sc'):
        raise SystemExit('cbench: no x64sc (VICE) in the path')

    columns = ['p8c']
    if have_ref:
        columns.append('prog8c')
    if have_oscar:
        columns += ['oscar64 -O3', 'oscar64 size']
    rows = {}
    bad = 0
    for name in names:
        rows[name] = {}
        for col in columns:
            work = os.path.join(base, name, col.replace(' ', '').replace('-', ''))
            shutil.rmtree(work, ignore_errors=True)
            os.makedirs(work)
            prg = os.path.join(work, name + '.prg')
            if col == 'p8c':
                src = prog8_source(name, work)
                ok, out = run([p8c, '-lib', lib, '-target', 'c64', '-out', work, src], work)
            elif col == 'prog8c':
                src = prog8_source(name, work)
                ok, out = run(['prog8c-llvm', '-target', 'c64', '-quiet', '-out', work, src], work)
            else:
                opts = ['-O3'] if col.endswith('-O3') else \
                    ['-O', '-Os', '-Oo', '-Oz', '-Op', '-dNOLONG', '-dNOFLOAT']
                files = [os.path.join(csrc, f) for f in (name + '.c', 'cia_timer.c', 'out.c', 'main.c')]
                ok, out = run([oscar, '-tf=prg', '-tm=c64', '-psci', '-dOSCAR64'] + opts + files +
                              ['-o=' + prg], work)
            if not ok or not os.path.isfile(prg):
                rows[name][col] = ('not built', None, None)
                print('cbench: %s with %s was not built:\n%s' % (name, col, out[-600:]), file=sys.stderr)
                bad += col == 'p8c'
                continue
            cycles, screen = measure(prg)
            size = os.path.getsize(prg)
            if cycles is None:
                rows[name][col] = (screen, None, size)
                bad += col == 'p8c'
            elif '[ok]' not in screen.lower():
                rows[name][col] = ('wrong result', None, size)
                with open(os.path.join(work, 'screen.txt'), 'w') as f:
                    f.write(screen)
                bad += col == 'p8c'
            else:
                rows[name][col] = (None, cycles, size)
            sys.stderr.write('.')
            sys.stderr.flush()
    sys.stderr.write('\n')

    def cell(entry, ref):
        problem, cycles, size = entry
        if cycles is None:
            return problem
        text = '%6.2f s' % (cycles / PAL_HZ)
        if ref:
            text += ' %5.2fx' % (cycles / ref)
        return text + ' %6d b' % size

    refcol = 'oscar64 -O3' if have_oscar else ('prog8c' if have_ref else None)
    print('C-Bench-64 on a PAL C64 in VICE: time of the benchmark (cycles / %d)%s, size of the program file'
          % (PAL_HZ, ', times %s' % refcol if refcol else ''))
    print('%-10s' % '' + ''.join('  %-25s' % c for c in columns))
    for name in names:
        ref = rows[name].get(refcol, (None, None, None))[1] if refcol else None
        print('%-10s' % name + ''.join('  %-25s' % cell(rows[name][c], ref) for c in columns))
    if not have_oscar:
        print('(no Oscar64: OSCAR64 names the compiler, CBENCH_SRC the directory benchmarks/src of C-Bench-64)')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
