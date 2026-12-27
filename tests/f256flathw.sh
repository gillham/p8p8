#!/bin/sh
# make f256flathw: the f256flat target on a real machine (there is no emulator of an
# F256 with a 65816).  Each program of tests/f256flat and the far memory tests is built,
# sent to the machine with p8f256run and what it leaves on the screen is compared with
# its .out file (tests/far: with the lines of tests/expected/farcheck.txt, letters small).
#
#   tests/f256flathw.sh <p8c>
#
# p8f256run's own settings apply (F256_MGR, FOENIXMGR, F256_PAUSE).  An F256K2 or Jr2
# with a 2x core from 020200B1 on.
p8c=$1
here=$(dirname "$0")
runner=${F256_RUN:-$here/../tools/f256hw.py}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8f256flat.XXXXXX")
same=0; different=0
one() {
    src=$1; expected=$2; name=$(basename "$src" .p8)
    if ! "$p8c" -lib "$here/../lib" -target f256flat -out "$work" "$src" > "$work/$name.log" 2>&1; then
        echo "NOT BUILT: $src"; head -5 "$work/$name.log"; different=$((different+1)); return
    fi
    python3 "$runner" --seconds "${F256_SECONDS:-15}" "$work/$name.pgz" 2>&1 | grep -v '^ *$' | sed 's/ *$//' > "$work/$name.out"
    if cmp -s "$expected" "$work/$name.out"; then
        echo "ok: $src"; same=$((same+1))
    else
        echo "DIFFERENT: $src"; diff "$expected" "$work/$name.out" | head -6; different=$((different+1))
    fi
}
for src in "$here"/f256flat/*.p8; do
    one "$src" "${src%.p8}.out"
done
one "$here/f256/farcopy.p8" "$here/f256/farcopy.out"
one "$here/f256/farword.p8" "$here/f256/farword.out"
one "$here/f256/gfx.p8" "$here/f256/gfx.out"
one "$here/f256/tiles.p8" "$here/f256/tiles.out"
one "$here/f256/bankdata.p8" "$here/f256/bankdata.out"
one "$here/programs/wordindex.p8" "$here/expected/wordindex-f256.txt"
for name in fardata farcomputed farlib; do
    awk -v want="-- C64, SuperCPU: $name," 'index($0, want) == 1 { on = 1; next } /^-- / { on = 0 } on { print tolower($0) }' \
        "$here/expected/farcheck.txt" | sed 's/ *$//' > "$work/$name.expected"
    one "$here/far/$name.p8" "$work/$name.expected"
done
echo "f256flat on the machine: $same the same, $different different"
[ "$different" = 0 ]
