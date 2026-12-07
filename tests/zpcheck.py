#!/usr/bin/env python3
"""Are the free zero page locations of a target really free?  (make zpcheck)

zpcheck.py P8C LIBDIR OUTDIR [target ...]

For each Commodore target that VICE has a machine for, and each %zeropage mode, two
checks of the list in the target's file (zp_basicsafe, zp_kernalsafe, zp_fullsafe):

1. In the emulator: a program fills every location of the list (but the library's
   scratch cells) with a value, lets the machine go on for five seconds, and looks
   whether the values are still there.  With full it does nothing but wait, so only
   the interrupt runs; with kernalsafe and basicsafe it also prints, moves the cursor
   and reads the keyboard through the ROM.  Once with 0 and once with $ff in every
   location, since some of them are switches.

2. From the ROM, where VICE's ROM files are found (VICE_DATA names the directory, or
   one of the usual places has them): the interrupt handler's code is followed
   (tools/zptrace.py) and nothing it reads or writes may be in the full list.  This
   also finds what the emulator run cannot: locations that change only when a key is
   pressed.

Not checked: that BASIC still works after a basicsafe program (the program is stopped
at its end), and anything about devices (disk, cassette).
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ZPTRACE = os.path.join(HERE, '..', 'tools', 'zptrace.py')

# target: the emulator and its options; ROM files (address=name in VICE's directory)
# and the entries of the interrupt handler: the handler itself and where the vectors
# it jumps through point to at the start
MACHINES = {
    'c64': dict(emu=['x64sc'],
                roms=['e000=C64/kernal-901227-03.bin'], irq=['ea31', 'eb48']),
    'c128': dict(emu=['x128'],
                 roms=['c000=C128/kernal-318020-05.bin', '4000=C128/basiclo-318018-04.bin',
                       '8000=C128/basichi-318019-04.bin'],
                 irq=['fa65', '4006', 'c5e1', 'c6ad']),
    'vic20': dict(emu=['xvic', '-memory', 'none'],
                  roms=['e000=VIC20/kernal.901486-07.bin'], irq=['eabf', 'ebdc']),
    'vic20plus3': dict(emu=['xvic', '-memory', '3k'],
                       roms=['e000=VIC20/kernal.901486-07.bin'], irq=['eabf', 'ebdc']),
    'vic20plus8': dict(emu=['xvic', '-memory', '8k'],
                       roms=['e000=VIC20/kernal.901486-07.bin'], irq=['eabf', 'ebdc']),
    'vic20plus24': dict(emu=['xvic', '-memory', '24k'],
                        roms=['e000=VIC20/kernal.901486-07.bin'], irq=['eabf', 'ebdc']),
    'plus4': dict(emu=['xplus4']),
    'pet32': dict(emu=['xpet', '-model', '4032'],
                  roms=['e000=PET/edit-4-40-n-60Hz.901499-01.bin', 'f000=PET/kernal-4.901465-22.bin'],
                  irq=['@fffe', 'e455'],
                  more=[('80 columns', ['xpet', '-model', '8032'],
                         ['e000=PET/edit-4-80-b-60Hz.901474-03.bin', 'f000=PET/kernal-4.901465-22.bin'])]),
}
MODES = ['basicsafe', 'kernalsafe', 'full']
KEYS = {'basicsafe': 'zp_basicsafe', 'kernalsafe': 'zp_kernalsafe', 'full': 'zp_fullsafe'}


def ranges(text):
    out = set()
    for part in text.replace(' ', '').split(','):
        if not part:
            continue
        a, _, b = part.partition('-')
        lo = int(a.lstrip('$'), 16)
        hi = int(b.lstrip('$'), 16) if b else lo
        out.update(range(lo, hi + 1))
    return out


def show(cells):
    cells = sorted(cells)
    out = []
    i = 0
    while i < len(cells):
        j = i
        while j + 1 < len(cells) and cells[j + 1] == cells[j] + 1:
            j += 1
        out.append('$%02x' % cells[i] if i == j else '$%02x-$%02x' % (cells[i], cells[j]))
        i = j + 1
    return ','.join(out)


def properties(libdir, target):
    props = {}
    with open(os.path.join(libdir, 'targets', target, 'target.properties')) as f:
        for line in f:
            if '=' in line and not line.lstrip().startswith('#'):
                key, _, value = line.partition('=')
                props[key.strip()] = value.strip()
    return props


def scratch_cells(props):
    cells = set()
    for key, size in (('zp_scratch_b1', 1), ('zp_scratch_reg', 1), ('zp_scratch_w1', 2),
                      ('zp_scratch_w2', 2), ('zp_scratch_ptr', 2)):
        if key in props:
            base = int(props[key].lstrip('$'), 16)
            cells.update(range(base, base + size))
    return cells


def program(mode, cells, value):
    cells = sorted(cells)
    lines = ['%import textio' if mode != 'full' else '%import syslib',
             '%zeropage dontuse',
             '',
             '; written by tests/zpcheck.py: the free zero page locations of %zeropage ' + mode,
             'main {',
             '    ubyte[%d] @nozp cells = [%s]' % (len(cells), ', '.join('$%02x' % c for c in cells)),
             '    ubyte[10] @nozp result',
             '',
             '    sub start() {',
             '        ubyte @nozp i',
             '        ubyte @nozp bad = 0',
             '        for i in 0 to %d' % (len(cells) - 1),
             '            @(cells[i] as uword) = %d' % value]
    busy = ['        txt.print("zero page")',
            '        txt.plot(3, 3)',
            '        txt.print_ub(123)',
            '        txt.nl()',
            '        txt.chrout(\'x\')',
            '        void cbm.GETIN()',
            '        void cbm.STOP()']
    if mode != 'full':
        lines += busy
    lines += ['        sys.wait(300)']
    if mode != 'full':
        lines += busy
    lines += ['        for i in 0 to %d {' % (len(cells) - 1),
              '            if @(cells[i] as uword) != %d {' % value,
              '                if bad < 8',
              '                    result[2 + bad] = cells[i]',
              '                bad++',
              '            }',
              '        }',
              '        result[1] = bad',
              '        result[0] = $a5',
              '    }',
              '}',
              '']
    return '\n'.join(lines)


def run(emu, directory, name):
    """Runs name.prg; returns the ten result bytes, or None when the end was not reached."""
    labels = {}
    with open(os.path.join(directory, name + '.vice-mon-list')) as f:
        for line in f:
            parts = line.split()
            if len(parts) == 3:
                labels[parts[2]] = parts[1]
    stop = labels.get('.p8_sys_startup:cleanup_at_exit')
    result = next((a for label, a in labels.items() if label.endswith('p8v_result')), None)
    if stop is None or result is None:
        return None
    last = '%04x' % (int(result, 16) + 9)
    dump = os.path.join(directory, 'result.bin')
    if os.path.exists(dump):
        os.remove(dump)
    with open(os.path.join(directory, 'mon.txt'), 'w') as f:
        f.write('break %s\ncommand 1 "bsave \\"result.bin\\" 0 %s %s"\n' % (stop, result, last))
    with open(os.path.join(directory, 'vice.log'), 'w') as log:
        proc = subprocess.Popen(emu + ['-console', '-warp', '-limitcycles', '120000000',
                                       '-moncommands', 'mon.txt', '-autostartprgmode', '1',
                                       '-autostart', name + '.prg'],
                                cwd=directory, stdout=log, stderr=log, stdin=subprocess.DEVNULL)
        waited = 0.0
        while proc.poll() is None and waited < 90 and not (os.path.exists(dump) and os.path.getsize(dump) >= 10):
            time.sleep(0.2)
            waited += 0.2
        time.sleep(0.2)
        if proc.poll() is None:
            proc.kill()
        proc.wait()
    if not os.path.exists(dump):
        return None
    data = open(dump, "rb").read()
    return data if len(data) >= 10 else None


def vice_data():
    places = [os.environ.get('VICE_DATA', ''), '/opt/homebrew/share/vice', '/usr/local/share/vice',
              '/usr/share/vice', '/usr/lib/vice', '/usr/lib64/vice']
    for place in places:
        if place and os.path.isdir(os.path.join(place, 'C64')):
            return place
    return None


def traced(data, roms, entries):
    """The zero page locations the code reads or writes, or None without the ROM files."""
    args = []
    for rom in roms:
        address, _, name = rom.partition('=')
        path = os.path.join(data, name)
        if not os.path.exists(path):
            return None
        args.append(address + '=' + path)
    out = subprocess.run([sys.executable, ZPTRACE] + args + ['--'] + entries,
                         capture_output=True, text=True).stdout
    found = re.search(r'^all +: (.*)$', out, re.M)
    return ranges(found.group(1)) if found else None


def main():
    p8c, libdir, outdir = sys.argv[1:4]
    targets = sys.argv[4:] or list(MACHINES)
    data = vice_data()
    wrong = 0
    runs = 0
    skipped = []
    for target in targets:
        machine = MACHINES[target]
        if subprocess.run(['which', machine['emu'][0]], capture_output=True).returncode != 0:
            skipped.append(target)
            continue
        props = properties(libdir, target)
        scratch = scratch_cells(props)
        variants = [('', machine['emu'], machine.get('roms'))] + [
            (' (' + name + ')', emu, roms) for name, emu, roms in machine.get('more', [])]
        for label, emu, roms in variants:
            for mode in MODES:
                free = ranges(props.get(KEYS[mode], ''))
                cells = free - scratch
                if not cells:
                    continue
                for value in (0, 255):
                    name = 'zp'
                    directory = os.path.join(outdir, '%s-%s-%d%s' % (target, mode, value, '-b' if label else ''))
                    os.makedirs(directory, exist_ok=True)
                    with open(os.path.join(directory, name + '.p8'), 'w') as f:
                        f.write(program(mode, cells, value))
                    built = subprocess.run([p8c, '-lib', libdir, '-target', target, '-out', directory,
                                            os.path.join(directory, name + '.p8')],
                                           capture_output=True, text=True)
                    what = '%s%s, %s, %d locations, filled with %d' % (target, label, mode, len(cells), value)
                    if built.returncode != 0:
                        print('WRONG ' + what + ': does not build')
                        print(built.stdout[-400:] + built.stderr[-400:])
                        wrong += 1
                        continue
                    result = run(emu, directory, name)
                    runs += 1
                    if result is None or result[0] != 0xa5:
                        print('WRONG ' + what + ': the program did not reach its end')
                        wrong += 1
                    elif result[1] != 0:
                        print('WRONG %s: %d changed: %s' % (what, result[1], show(result[2:2 + min(result[1], 8)])))
                        wrong += 1
                    else:
                        print('ok    ' + what)
            if data and roms and 'irq' in machine:
                touched = traced(data, roms, machine['irq'])
                full = ranges(props.get('zp_fullsafe', ''))
                if touched is None:
                    print('      %s%s: no ROM files for the trace' % (target, label))
                elif touched & full:
                    print('WRONG %s%s: in zp_fullsafe and used by the interrupt handler: %s'
                          % (target, label, show(touched & full)))
                    wrong += 1
                else:
                    print('ok    %s%s: the interrupt handler uses nothing of zp_fullsafe (from the ROM)'
                          % (target, label))
    if skipped:
        print('no emulator for: ' + ' '.join(skipped))
    print('zero page check: %d runs, %d wrong' % (runs, wrong))
    sys.exit(1 if wrong else 0)


if __name__ == '__main__':
    main()
