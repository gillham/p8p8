#!/bin/sh
# tools/p8rpassets.py: pictures and a sound made by tests/m65assets/pictures.py are
# converted for the Picocomputer 6502, and what the tool says and writes is printed
# (make rpassets compares that with tests/expected/rpassets.txt).  Needs python3.
here=$(cd "$(dirname "$0")/.." && pwd)
tool="$here/tools/p8rpassets.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_rpassets.XXXXXX")
trap 'rm -rf "$work"' EXIT
python3 "$here/tests/m65assets/pictures.py" "$work" || exit 1
cd "$work" || exit 1
show() {
    for f in "$@"; do
        echo "-- $f"
        od -An -v -tx1 "$f" | sed 's/^ *//; s/  */ /g' | grep -v '^ *$' | head -6
    done
}
run() {
    echo "== $*"
    python3 "$tool" "$@" 2>&1
}
run tiles arena.png -o arena
show arena.map arena.pal arena.tiles
run tiles arena.png -o two --bpp 2
run tiles arena.png -o big --size 16
run sprite squares.png -o sq --size 8
show sq.spr sq.pal
run sprite ship.png -o ship --size 8
run bitmap ship.png -o ship --keep
show ship.bin ship.pal
run bitmap ship.png -o plain
show plain.pal
run bitmap ship.png -o few --bpp 2
run bitmap squares.png -o squares --bpp 8
show squares.bin
run bitmap squares.png -o few --bpp 1
run sample beep.wav -o beep.raw
show beep.raw
run sample beep.wav -o slow.raw --rate 4000
run bitmap arena.png -o bad --bpp 3
run tiles squares.png -o bad --size 12
