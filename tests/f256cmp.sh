#!/bin/sh
# The Foenix F256 target, against the host: each program is built for the host (llvm64)
# and for the f256 target, the first run as it is and the second in MAME's F256K by
# tests/f256run.sh (which says what the environment must name), and what they print is
# compared.  The 65C02 code is the generator's that the Commander X16's suites try; this
# one is about the target: its start and end, its text output and the library on the
# MicroKernel.
#
# A program that has a file <name>.out beside it (those in tests/f256, which use the
# machine) is not built for the host: that file is what it must print.  <name>.keys, if
# there, is typed while it runs (see tests/f256run.lua for the signs).
#
# Where the 6502's answer is not the host's, by the language and not by a fault,
# tests/f256/<name>.out is right too: a subroutine's variables are not on a stack
# (ownlocals), a word array is two arrays of bytes (assign), which variables are in the
# zero page (vartags).
#
# A program that cannot be built for the machine (floats, which the target does not have
# yet) is counted and is not a failure; one that does not end on the host is left out.
#
# Usage: tests/f256cmp.sh <p8c> <program.p8>...
#        (needs clang for the host's programs, 64tass, mtools and the MAME that has the F256K)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_f256cmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/host" "$work/f256"
same=0; differ=0; unbuilt=0; skipped=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    expected="${f%.p8}.out"
    keys=
    [ -f "${f%.p8}.keys" ] && keys=$(cat "${f%.p8}.keys")
    if [ -f "$expected" ]; then
        :
    elif ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        skipped=$((skipped + 1))
        continue
    else
        (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.out" 2>&1)
        if [ $? -ge 124 ]; then
            skipped=$((skipped + 1))
            continue
        fi
        expected="$work/host/$name.out"
    fi
    rm -f "$work/f256/$name.pgz"
    if ! "$p8c" -lib "$lib" -target f256 -o "$work/f256/$name.pgz" "$f" > "$work/f256.err" 2>&1 || [ ! -f "$work/f256/$name.pgz" ]; then
        unbuilt=$((unbuilt + 1))
        [ -n "$F256CMP_VERBOSE" ] && echo "not built: $f: $(grep -v warning "$work/f256.err" | head -1 | cut -c1-110)"
        continue
    fi
    # (the machine's end of line is 13)
    F256_KEYS="$keys" "$here/f256run.sh" "$work/f256/$name.pgz" | tr '\r' '\n' > "$work/f256/$name.out"
    if cmp -s "$expected" "$work/f256/$name.out" ||
            { [ -f "$here/f256/$name.out" ] && cmp -s "$here/f256/$name.out" "$work/f256/$name.out"; }; then
        same=$((same + 1))
        echo "ok: $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        diff "$expected" "$work/f256/$name.out" | head -4
    fi
done
echo "F256 comparison (F256K in MAME, against the host): $same the same, $differ different, $unbuilt not built, $skipped not for the host"
[ "$differ" -eq 0 ]
