#!/bin/sh
# The SNES target: each program is built for the host (llvm64) and for the snes target,
# the first run as it is and the second in MAME by tests/snesrun.sh, and what they
# print is compared.  The machine has no floats: a program that cannot be built is
# counted, with the first thing that is said, and is not a failure.  Neither is a
# program of tests/snes/romdata.txt that the build refuses (it writes to data that is
# ROM on this machine) or that prints something else (it does so through a pointer,
# which the build cannot see, or it prints addresses).
#
# Usage: tests/snescmp.sh <p8c> <program.p8>...
#        (needs clang, 64tass, mame, and SNES_ROMS: a directory with MAME's ROM for snes)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$SNES_ROMS" ]; then
    echo "SNES comparison: not run (SNES_ROMS names no directory with MAME's ROM for snes)"
    exit 0
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_snescmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/host" "$work/snes"
same=0; differ=0; refused=0; unbuilt=0; skipped=0; romdata=0; stale=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    if ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        skipped=$((skipped + 1))
        continue
    fi
    "$p8c" -lib "$lib" -target snes -out "$work/snes" "$f" > "$work/snes.err" 2>&1
    if [ $? -ne 0 ] || [ ! -f "$work/snes/$name.sfc" ]; then
        if grep -q "ROMable code: this writes into the program" "$work/snes.err"; then
            # (every program for this machine is ROM, and the build says where it writes to itself)
            refused=$((refused + 1))
            grep -qx "$f" "$here/snes/romdata.txt" || { differ=$((differ + 1)); echo "REFUSED, and not in tests/snes/romdata.txt: $f"; }
            continue
        fi
        unbuilt=$((unbuilt + 1))
        echo "not built: $f: $(grep -v warning "$work/snes.err" | head -1 | cut -c1-110)"
        continue
    fi
    (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.out" 2>&1)
    if [ $? -ge 124 ]; then
        skipped=$((skipped + 1))    # (it does not end on the host, or it is for a machine's memory)
        continue
    fi
    SNES_PAD= SNES_SCREEN= "$here/snesrun.sh" "$work/snes/$name.sfc" > "$work/snes/$name.out" 2> "$work/snes/$name.err"
    if cmp -s "$work/host/$name.out" "$work/snes/$name.out"; then
        same=$((same + 1))
        echo "ok: $f"
        if grep -qx "$f" "$here/snes/romdata.txt"; then
            stale=$((stale + 1))
            echo "  (it is in tests/snes/romdata.txt, and prints the same: take it out)"
        fi
    elif grep -qx "$f" "$here/snes/romdata.txt"; then
        # (it writes to data that is in the ROM: see the list)
        romdata=$((romdata + 1))
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        diff "$work/host/$name.out" "$work/snes/$name.out" | head -4
    fi
done
# the machine's own programs (the text screen, the controllers): what they print is
# compared with what is kept beside them.  What they draw is not looked at.
for f in "$here"/snes/*.p8; do
    [ -f "$f" ] || continue
    name=$(basename "$f" .p8)
    "$p8c" -lib "$lib" -target snes -out "$work/snes" "$f" > "$work/snes.err" 2>&1
    pad=
    [ -f "$here/snes/$name.pad" ] && pad=$(cat "$here/snes/$name.pad")    # (the buttons that are held, by frame)
    SNES_PAD=$pad SNES_SCREEN= "$here/snesrun.sh" "$work/snes/$name.sfc" > "$work/snes/$name.out" 2> "$work/snes/$name.err"
    if cmp -s "$here/snes/$name.out" "$work/snes/$name.out"; then
        same=$((same + 1))
        echo "ok: tests/snes/$name.p8"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: tests/snes/$name.p8"
        head -3 "$work/snes.err"
        diff "$here/snes/$name.out" "$work/snes/$name.out" | head -4
    fi
done
echo "SNES comparison (snes in MAME, against the host): $same the same, $differ different, $refused refused for writing into the ROM, $romdata more that differ as listed, $unbuilt not built, $skipped not for the host"
[ "$differ" -eq 0 ] && [ "$stale" -eq 0 ]
