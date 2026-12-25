#!/usr/bin/env python3
"""p8f256run: runs a program on a real Foenix F256 over its USB debug port and prints
the text screen it leaves.

    p8c -target f256 -o prog.pgz prog.p8
    p8f256run [--seconds N] prog.pgz

The program (a .pgz of p8c, with the label list prog.vice-mon-list that p8c writes beside
it) is changed in a copy: where it would end and hand the machine back to the kernel
(which starts the machine again and clears the screen) it copies the text screen to
$8000 and to $a001, sets a mark and waits.  The copy is loaded with FoenixMgr's run-pgz; after N
seconds (10) the copy of the screen is read back, which resets the machine.  What is printed is the screen's lines; the exit status is 124 when
the program had not ended by then (the screen is not read then: see --live).

--live reads the text screen's copy even when the program has not ended: it is only
there when the program itself called the copying routine, so this is of use to programs
that jump to $bf00 on their own.

The tool that talks to the machine is F256_MGR (a command line; default "foenixmgr",
the Go tool, or "fnxmgr" when there is no such command).  Both are understood: the Go
tool takes "run-pgz FILE" and "dump --address A --count N"; the Python one
"--run-pgz FILE" and "--dump A --count N".  Its configuration must have
cpu=65c02: with cpu=65816 run-pgz sets a reset vector in RAM that the MicroKernel never
looks at, and nothing starts.

Every read resets the machine, and the next one waits F256_PAUSE seconds (3) for it to
start again: reads at once after each other left a machine with a core of late 2026 in
the kernel's monitor.

The program must leave $8000-$bfff alone and be below $8000.

There are two copies because a debug port was seen to read bytes at odd addresses with
bit 5 set ("[" as "{"): a character is taken from the copy that has it at an even
address.
"""
import os, re, shlex, shutil, subprocess, sys, tempfile, time

# sei; copy 19 pages from $c000 (with $01 = 2) to $8000 and to $a001; $bff0 = $a5;
# $0080 = 0; loop
STUB = bytes.fromhex("78a50148a9028501a900a2802022bfa901a2a02022bf688501a9a58df0bf6480"
                     "80fe85fd86fe64fba9c085fca213a000b1fb91fdc8d0f9e6fce6fecad0f260")
STUB_AT, COPY_AT, COPY2_AT, MARK_AT, SCREEN = 0xbf00, 0x8000, 0xa001, 0xbff0, 4800


PAUSE = float(os.environ.get("F256_PAUSE", "3"))


def manager():
    line = os.environ.get("F256_MGR")
    if not line:
        line = "foenixmgr" if shutil.which("foenixmgr") else "fnxmgr"
    cmd = shlex.split(line)
    return cmd, os.path.basename(cmd[0]) == "foenixmgr"


def run(args, cwd):
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=120)


def patched(pgz, out):
    data = bytearray(open(pgz, "rb").read())
    labels = os.path.splitext(pgz)[0] + ".vice-mon-list"
    end = None
    for line in open(labels):
        p = line.split()
        if len(p) == 3 and p[2] == ".p8_sys_startup:cleanup_at_exit":
            end = int(p[1], 16)
    if data[0:1] != b"Z" or end is None:
        sys.exit("p8f256run: not a .pgz of p8c -target f256 with its label list beside it")
    at = int.from_bytes(data[1:4], "little")
    size = int.from_bytes(data[4:7], "little")
    if not at <= end < at + size or at + size > COPY_AT:
        sys.exit("p8f256run: the program reaches $8000, where the screen's copies go")
    data[7 + end - at:7 + end - at + 3] = bytes([0x4c, STUB_AT & 255, STUB_AT >> 8])
    def segment(where, what):
        return where.to_bytes(3, "little") + len(what).to_bytes(3, "little") + what
    body, start = data[:7 + size], data[7 + size:]
    open(out, "wb").write(body + segment(STUB_AT, STUB) + segment(MARK_AT, b"\0") + start)


def dump(cmd, go, address, count, cwd):
    if go:
        r = run(cmd + ["dump", "--address", "%x" % address, "--count", "%x" % count], cwd)
    else:
        r = run(cmd + ["--dump", "%x" % address, "--count", "%x" % count], cwd)
    got = bytearray()
    for line in r.stdout.splitlines():
        # the address, then groups of hex digits; what follows them is the text column
        m = re.match(r"^\s*([0-9A-Fa-f]{4,8}):?\s+((?:[0-9A-Fa-f]{2,16}\s)+)", line + " ")
        if m:
            got += bytes.fromhex(re.sub(r"\s", "", m.group(2)))
    # (the read reset the machine: it is left to start before the next one)
    time.sleep(PAUSE)
    return got[:count]


def main():
    args = sys.argv[1:]
    seconds, live = 10.0, False
    while args and args[0].startswith("--"):
        if args[0] == "--seconds" and len(args) > 1:
            seconds = float(args[1]); args = args[2:]
        elif args[0] == "--live":
            live = True; args = args[1:]
        else:
            sys.exit(__doc__)
    if len(args) != 1:
        sys.exit(__doc__)
    cmd, go = manager()
    with tempfile.TemporaryDirectory() as work:
        copy = os.path.join(work, "run.pgz")
        patched(args[0], copy)
        r = run(cmd + (["run-pgz", copy] if go else ["--run-pgz", copy]), work)
        if r.returncode != 0:
            sys.exit("p8f256run: run-pgz failed:\n" + r.stdout + r.stderr)
        time.sleep(seconds)
        # (no "stop": the processor is held while memory is read, and the reset that
        # follows a read leaves the copies where they are.  A core of late 2026 does
        # not come back from "stop" at all.)
        ended = dump(cmd, go, MARK_AT, 16, work)[:1] == b"\xa5"
        screen = bytearray()
        if ended or live:
            second = bytearray()
            for part in range(0, SCREEN, 0x400):
                screen += dump(cmd, go, COPY_AT + part, min(0x400, SCREEN - part), work)
                second += dump(cmd, go, COPY2_AT + part, min(0x400, SCREEN - part), work)
            for i in range(1, min(len(screen), len(second)), 2):
                screen[i] = second[i]
    for row in range(0, len(screen), 80):
        text = screen[row:row + 80].decode("latin-1").rstrip(" \0")
        if text:
            print(text)
    if not ended:
        print("p8f256run: the program had not ended after %g seconds" % seconds, file=sys.stderr)
        sys.exit(124)


if __name__ == "__main__":
    main()
