#!/usr/bin/env python3
"""make fmtcheck: tools/p8fmt.py against its samples and against every Prog8 source here.

    tests/fmtcheck.py build/llvm64/p8c [directory ...]

1. tests/p8fmt/*.p8 formatted must be the *.expected beside them, also with the
   line ends of Windows.
2. Every *.p8 below the directories (default: the compiler's sources, the library,
   upstream's examples and library, the tests) is formatted in memory - nothing is
   written.  p8fmt's own check must hold (the same tokens and comments; a second
   run changes nothing), and p8c must parse the result to the same tree as the
   original (p8c -parse -ast -nopos).
"""
import glob
import importlib.util
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
spec = importlib.util.spec_from_file_location('p8fmt', os.path.join(ROOT, 'tools', 'p8fmt.py'))
p8fmt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(p8fmt)


def tree(p8c, path):
    r = subprocess.run([p8c, '-parse', '-ast', '-nopos', path],
                       capture_output=True, text=True, errors='replace')
    return r.returncode, r.stdout


def main():
    p8c = sys.argv[1]
    dirs = sys.argv[2:] or [d for d in (
        'src', 'lib/common', 'lib/targets', 'tests',
        '.prog8-reference/examples', '.prog8-reference/compiler/res/prog8lib')
        if os.path.isdir(os.path.join(ROOT, d))]
    bad = 0

    samples = sorted(glob.glob(os.path.join(HERE, 'p8fmt', '*.p8')))
    for path in samples:
        text = open(path, encoding='utf-8').read()
        want = open(path[:-3] + '.expected', encoding='utf-8').read()
        got = p8fmt.checked_format(text)
        if got != want:
            print('fmtcheck: %s is not formatted as expected' % os.path.relpath(path, ROOT))
            bad += 1
        dos = p8fmt.checked_format(text.replace('\n', '\r\n'))
        if dos != want.replace('\n', '\r\n'):
            print('fmtcheck: %s with CR LF line ends is not formatted as expected'
                  % os.path.relpath(path, ROOT))
            bad += 1
    print('p8fmt samples: %d, %d wrong' % (len(samples), bad))

    files = same = failed = different = 0
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, 'formatted.p8')
        for d in dirs:
            for root, subdirs, names in os.walk(os.path.join(ROOT, d)):
                subdirs.sort()
                for name in sorted(names):
                    if not name.endswith('.p8'):
                        continue
                    path = os.path.join(root, name)
                    files += 1
                    try:
                        text = open(path, 'rb').read().decode('utf-8')
                        result = p8fmt.checked_format(text)
                    except Exception as e:
                        print('fmtcheck: %s: %s: %s'
                              % (os.path.relpath(path, ROOT), type(e).__name__, e))
                        failed += 1
                        continue
                    if result == text:
                        same += 1
                        continue
                    with open(out, 'w', encoding='utf-8', newline='') as f:
                        f.write(result)
                    before = tree(p8c, path)
                    after = tree(p8c, out)
                    if before[0] != after[0] or (before[0] == 0 and before[1] != after[1]):
                        print('fmtcheck: %s: the formatted file parses differently'
                              % os.path.relpath(path, ROOT))
                        different += 1
    print('p8fmt on %d sources: %d already formatted, %d not read, %d that parse differently'
          % (files, same, failed, different))
    sys.exit(1 if bad or failed or different else 0)


if __name__ == '__main__':
    main()
