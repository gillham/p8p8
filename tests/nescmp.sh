#!/bin/sh
# The NES target: each program is built for the host (llvm64) and for the nes target,
# the first run as it is and the second in nes_py by tests/nesrun.py, and what they
# print is compared.  The machine has 2 KB of RAM and no floats: a program that does
# not fit or cannot be built is counted, with the first thing that is said, and is not
# a failure.  Neither is a program of tests/nes/romdata.txt that the build refuses (it
# writes to data that is ROM on this machine) or that prints something else (it does
# so through a pointer, which the build cannot see, or it prints addresses).
#
# Usage: tests/nescmp.sh <p8c> <program.p8>...
#        (needs clang, 64tass, and NES_PYTHON: a Python that has the nes_py package)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
target=${NES_TARGET:-nes}           # (nesmmc1: the cartridge with the MMC1)
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$NES_PYTHON" ]; then
    echo "NES comparison: not run (NES_PYTHON names no Python with nes_py)"
    exit 0
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_nescmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/host" "$work/nes"
same=0; differ=0; refused=0; unbuilt=0; skipped=0; romdata=0; stale=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    if ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        skipped=$((skipped + 1))
        continue
    fi
    "$p8c" -lib "$lib" -target "$target" -out "$work/nes" "$f" > "$work/nes.err" 2>&1
    if [ $? -ne 0 ] || [ ! -f "$work/nes/$name.nes" ]; then
        if grep -q "ROMable code: this writes into the program" "$work/nes.err"; then
            # (every program for this machine is ROM, and the build says where it writes to itself)
            refused=$((refused + 1))
            grep -qx "$f" "$here/nes/romdata.txt" || { differ=$((differ + 1)); echo "REFUSED, and not in tests/nes/romdata.txt: $f"; }
            continue
        fi
        unbuilt=$((unbuilt + 1))
        echo "not built: $f: $(grep -v warning "$work/nes.err" | head -1 | cut -c1-110)"
        continue
    fi
    (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.out" 2>&1)
    if [ $? -ge 124 ]; then
        skipped=$((skipped + 1))    # (it does not end on the host, or it is for a machine's memory)
        continue
    fi
    "$NES_PYTHON" "$here/nesrun.py" "$work/nes/$name.nes" --frames ${NES_FRAMES:-7200} > "$work/nes/$name.out" 2> "$work/nes/$name.err"
    if cmp -s "$work/host/$name.out" "$work/nes/$name.out"; then
        same=$((same + 1))
        echo "ok: $f"
        if grep -qx "$f" "$here/nes/romdata.txt"; then
            stale=$((stale + 1))
            echo "  (it is in tests/nes/romdata.txt, and prints the same: take it out)"
        fi
    elif grep -qx "$f" "$here/nes/romdata.txt"; then
        # (it writes to data that is in the ROM: see the list)
        romdata=$((romdata + 1))
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        diff "$work/host/$name.out" "$work/nes/$name.out" | head -4
    fi
done
# the machine's own programs (the draw queue, the sprites, the sound, the controllers): what they print
# is compared with what is kept beside them.  What they draw is not looked at.
for f in "$here"/nes/*.p8; do
    name=$(basename "$f" .p8)
    "$p8c" -lib "$lib" -target "$target" -out "$work/nes" "$f" > "$work/nes.err" 2>&1
    pad=
    [ -f "$here/nes/$name.pad" ] && pad=$(cat "$here/nes/$name.pad")    # (the buttons that are held, by frame)
    "$NES_PYTHON" "$here/nesrun.py" "$work/nes/$name.nes" --frames ${NES_FRAMES:-7200} --pad "$pad" > "$work/nes/$name.out" 2> "$work/nes/$name.err"
    if cmp -s "$here/nes/$name.out" "$work/nes/$name.out"; then
        same=$((same + 1))
        echo "ok: tests/nes/$name.p8"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: tests/nes/$name.p8"
        head -3 "$work/nes.err"
        diff "$here/nes/$name.out" "$work/nes/$name.out" | head -4
    fi
done
echo "NES comparison ($target in nes_py, against the host): $same the same, $differ different, $refused refused for writing into the ROM, $romdata more that differ as listed, $unbuilt not built, $skipped not for the host"
[ "$differ" -eq 0 ] && [ "$stale" -eq 0 ]
