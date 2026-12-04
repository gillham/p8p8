#!/bin/sh
# tools/p8m65assets.py: pictures and a sound made by tests/m65assets/pictures.py are
# converted, and what the tool says and writes is printed (make m65assets compares
# that with tests/expected/m65assets.txt).  Needs python3.
here=$(cd "$(dirname "$0")/.." && pwd)
tool="$here/tools/p8m65assets.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_m65assets.XXXXXX")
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
run tiles arena.png -o plain --no-flips --base 16 --first 100
show plain.map plain.pal
run sprite ship.png -o ship --height 12
show ship.spr ship.pal
run sprite squares.png -o sq
show sq.spr sq.pal
run sheet squares.png -o squares --first 48
show squares.sheet squares.pal
run sheet ship.png -o shipsheet
show shipsheet.pal
run sample beep.wav -o beep.raw --rate 8000
show beep.raw
run sample beep.wav -o full.raw
# what is refused
run sheet arena.png -o x --first 253
run tiles ship.png -o x
run sprite arena.png -o x
run tiles arena.png -o x --most 2
run sheet nothere.png -o x
run sample arena.png -o x
