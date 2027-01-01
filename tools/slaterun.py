#!/usr/bin/env python3
"""Runs programs for Slate (NAME.app, built with -target slate) in x16emu and prints
what each wrote to its output.

    slaterun.py [-t polls] [-i input-file] [-o directory] program.app ...

All programs are put on one SD card image; Slate is started once, its terminal is
opened with the emulated mouse, and "run NAME.APP > NAME.TXT" is typed for each.  The
output is then read from the card.  With more than one program each output follows a
line "== name"; with -o every output is written to a file in that directory instead,
name.out.

The environment says where things are:
  SLATE_SRC   a checkout of Slate with its ROM built (build/SHL_SLT_ROM.BIN); its
              tests' helpers (tests/term.py, tests/card.py) make the key presses and
              the card.  Nothing is written there.
  SLATE_EMU   an x16emu with Slate's test patch (tests/emulator in that checkout): it
              takes keyboard and mouse input from a file
  SLATE_ROM   (optional) another ROM file
Needs mtools.  TMPDIR is where the work files go.
"""
import os, pathlib, subprocess, sys, tempfile

def main():
    args = sys.argv[1:]
    polls, stdin, outdir = 150, None, None
    while args and args[0] in ("-t", "-i", "-o"):
        if args[0] == "-t": polls = int(args[1])
        elif args[0] == "-o": outdir = pathlib.Path(args[1])
        else: stdin = pathlib.Path(args[1]).read_bytes()
        args = args[2:]
    src, emu = os.environ.get("SLATE_SRC"), os.environ.get("SLATE_EMU")
    if not src or not emu or not args:
        sys.exit("slaterun: SLATE_SRC and SLATE_EMU must name Slate's checkout and the emulator with its test patch")
    src = pathlib.Path(src)
    rom = pathlib.Path(os.environ.get("SLATE_ROM") or src / "build/SHL_SLT_ROM.BIN")
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(src / "tests")); sys.path.insert(0, str(src / "tools"))
    keep, sys.argv = sys.argv, [sys.argv[0], str(rom)]
    import card, term
    sys.argv = keep
    work = pathlib.Path(tempfile.mkdtemp(prefix="p8p8_slate."))
    c = card.Card(work / "card.img", 40, 1)
    session = term.Term()
    names = []
    for n, a in enumerate(args):
        short = f"P{n}"
        c.add(short + ".APP", pathlib.Path(a).read_bytes())
        names.append(short)
        line = f"run {short}.APP"
        if stdin is not None:
            c.add(short + ".IN", stdin); line += f" < {short}.IN"
        session.run(line + f" > {short}.TXT", polls)
    # (a program that takes longer than its turn is not cut short: what is typed
    # meanwhile waits for the shell, and the emulator runs on for a while at the end)
    session.wait(400 + 50 * len(args))
    (work / "feed").write_bytes(session.out)
    (work / "rom.bin").write_bytes(rom.read_bytes())
    env = dict(os.environ, SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy",
               X16_FEED=str(work / "feed"), X16_FEED_END="200", X16_RTC="2026-01-02 03:04:05")
    try:
        subprocess.run([emu, "-c816", "-rom", str(work / "rom.bin"), "-warp", "-sound", "none", "-dump", "V",
                        "-sdcard", str(c.path)], cwd=work, env=env, timeout=60 + len(args) * 20,
                       stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except subprocess.TimeoutExpired:
        print("slaterun: the emulator did not end", file=sys.stderr)
    for a, short in zip(args, names):
        r = subprocess.run(["mcopy", "-i", c.drive, f"::{short}.TXT", "-"], capture_output=True)
        if outdir:
            (outdir / (pathlib.Path(a).stem + ".out")).write_bytes(r.stdout if r.returncode == 0 else b"(no output file)\n")
            continue
        if len(args) > 1: print("== " + a)
        sys.stdout.flush()
        sys.stdout.buffer.write(r.stdout if r.returncode == 0 else b"(no output file)\n")
        sys.stdout.flush()
    if not os.environ.get("SLATE_KEEP"):
        for f in work.iterdir(): f.unlink()
        work.rmdir()
    else:
        print("kept: " + str(work), file=sys.stderr)

main()
