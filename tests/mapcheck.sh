#!/bin/sh
# The program's map (-map, name.p8map) for every CPU p8p8 writes code for: test
# programs are built for a number of targets, and tools/p8size.py --check says of
# each map whether its entries fill the program's regions to the byte (the code and
# data, the variables) with nothing of the wrong kind in them.  Then what must be in
# a map is looked for: the main block's subroutine, and its array with its 100 bytes.
# Programs with overlays: each overlay's entries must fill it.  Programs that do not
# fit: the build fails and the map is written all the same.
# A target whose assembler is not installed is left out.
#
# Usage: tests/mapcheck.sh <p8c>      (needs python3; 64tass, lwasm, z88dk, vasm, nasm)
p8c=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
here=$(cd "$(dirname "$0")" && pwd)
lib=$here/../lib
size="python3 $here/../tools/p8size.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_mapcheck.XXXXXX")
trap 'rm -rf "$work"' EXIT
PATH="${Z88DK:+$Z88DK/bin:}$PATH"
good=0
bad=0
skipped=0

# one <name> <assembler> <program> <p8c options...>
one() {
    name=$1; tool=$2; source=$3; shift 3
    if ! command -v "$tool" > /dev/null 2>&1; then
        skipped=$((skipped + 1)); return
    fi
    mkdir "$work/$name"
    map=$work/$name/$(basename "$source" .p8).p8map
    if ! "$p8c" -lib "$lib" "$@" -map -out "$work/$name" "$here/$source" > "$work/$name/log" 2>&1 || [ ! -f "$map" ]; then
        echo "$name: not built: $(grep -v warning "$work/$name/log" | head -1)"; bad=$((bad + 1)); return
    fi
    if ! $size "$map" --check --map > "$work/$name/out" 2> "$work/$name/err"; then
        echo "$name: $(sed "s|$work/||" "$work/$name/err" | head -3)"; bad=$((bad + 1)); return
    fi
    case $source in
    */sizes.p8)
        if ! grep -q '^code [0-9a-f]* [0-9]* main start$' "$map" || ! grep -q '^code [0-9a-f]* [0-9]* main start.inner$' "$map" ||
           ! grep -q '^var [0-9a-f]* 100 main table$' "$map" || ! grep -q '^module main .*sizes.p8$' "$map"; then
            echo "$name: main.start, main.start.inner, main.table (100 bytes) or the module of main is not in the map"
            bad=$((bad + 1)); return
        fi ;;
    overlay/*)
        # a program with overlays: every overlay's place, and what is in it
        if ! grep -q '^window [0-9a-f]* [0-9a-f]*$' "$map" || ! grep -q '^overlay [0-9]* [0-9a-f]* [0-9a-f]*$' "$map" ||
           ! grep -q '^in [0-9]* code [0-9a-f]* [0-9]* ' "$map" || ! grep -q '^ways_in [0-9]*$' "$map"; then
            echo "$name: the window, an overlay, what is in it or the ways in are not in the map"
            bad=$((bad + 1)); return
        fi ;;
    esac
    case $source in
    overlay/*)
        # what cannot go into an overlay, and p8analyze on the build: it must run, find
        # every way in (the map's ways_in is not 0), and write its lines
        if ! grep -q '^placing [a-z]*$' "$map" || ! grep -q '^stays main start ' "$map"; then
            echo "$name: how overlays are placed, or what stays, is not in the map"
            bad=$((bad + 1)); return
        fi
        analyze="python3 $here/../tools/p8analyze.py"
        if ! $analyze overlays "${map%.p8map}.asm" --suggest > "$work/$name/analysis" 2>&1 ||
           ! $analyze overlays "${map%.p8map}.asm" --suggest --json > "$work/$name/analysis.json" 2>&1 ||
           ! $analyze overlays "${map%.p8map}.asm" --suggest --callbacks > "$work/$name/analysis.callbacks" 2>&1 ||
           ! grep -q '^as it is (from the map):' "$work/$name/analysis" || ! grep -q '^the overlay lines:' "$work/$name/analysis"; then
            echo "$name: p8analyze: $(head -2 "$work/$name/analysis")"
            bad=$((bad + 1)); return
        fi
        # (the ways into routines of the library, whose names do not say where the block's ends)
        case $source in */libsub.p8)
            if ! grep -q '(3 ways into overlays' "$work/$name/analysis"; then
                echo "$name: p8analyze does not find the three ways into overlays"; bad=$((bad + 1)); return
            fi ;;
        esac ;;
    esac
    good=$((good + 1))
}

# unfit <name> <what the report must say> <program> <p8c options...>: a program that
# does not fit.  The build fails, and the map of the program as it would be is there.
unfit() {
    name=$1; wanted=$2; source=$3; shift 3
    if ! command -v 64tass > /dev/null 2>&1; then
        skipped=$((skipped + 1)); return
    fi
    mkdir "$work/$name"
    base=$work/$name/$(basename "$source" .p8)
    if "$p8c" -lib "$lib" "$@" -map -out "$work/$name" "$here/$source" > "$work/$name/log" 2>&1; then
        echo "$name: built, and it was not to fit"; bad=$((bad + 1)); return
    fi
    if [ ! -f "$base.p8map" ]; then
        echo "$name: no map of the program that does not fit"; bad=$((bad + 1)); return
    fi
    if [ -f "$base.prg" ]; then
        echo "$name: a program file is left of the build that failed"; bad=$((bad + 1)); return
    fi
    if ! $size "$base.p8map" --check --map > "$work/$name/out" 2> "$work/$name/err"; then
        echo "$name: $(sed "s|$work/||" "$work/$name/err" | head -3)"; bad=$((bad + 1)); return
    fi
    if ! grep -q "$wanted" "$work/$name/out"; then
        echo "$name: the report does not say: $wanted"; bad=$((bad + 1)); return
    fi
    good=$((good + 1))
}

one c64 64tass mapcheck/sizes.p8 -target c64
one cx16 64tass mapcheck/sizes.p8 -target cx16
one cx16-varshigh 64tass mapcheck/sizes.p8 -target cx16 -varshigh 1
one cx16-varsgolden 64tass mapcheck/sizes.p8 -target cx16 -varsgolden
one c64-floats 64tass mapcheck/withfloats.p8 -target c64
one mega65 64tass mapcheck/sizes.p8 -target mega65
one gametank 64tass mapcheck/sizes.p8 -target gametank
one cpm z88dk-z80asm mapcheck/sizes.p8 -target cpm
one trs80m4 z88dk-z80asm mapcheck/sizes.p8 -target trs80m4
one cpm-floats zcc mapcheck/withfloats.p8 -target cpm
one coco2 lwasm mapcheck/sizes.p8 -target coco2
one coco3ram lwasm mapcheck/sizes.p8 -target coco3ram
one coco3ram-above lwasm cocosys/bigcode.p8 -target coco3ram
one amiga500 vasmm68k_mot mapcheck/sizes.p8 -target amiga500
one qemu68k vasmm68k_mot mapcheck/sizes.p8 -target qemu68k
one atarist vasmm68k_mot mapcheck/sizes.p8 -target atarist
one macplus vasmm68k_mot mapcheck/sizes.p8 -target macplus
one dos nasm mapcheck/sizes.p8 -target dos
one dosexe nasm mapcheck/sizes.p8 -target dosexe
one dos-floats nasm mapcheck/withfloats.p8 -target dos
one dosexe-floats nasm mapcheck/withfloats.p8 -target dosexe -floats soft
one c64-overlays 64tass overlay/data.p8 -target c64
one cx16-overlays 64tass overlay/data.p8 -target cx16
one mega65-overlays 64tass overlay/data.p8 -target mega65
one mega65-overlays-listed 64tass overlay/libsub.p8 -target mega65
one gametank-overlays 64tass overlay/cartridge.p8 -target gametank
unfit vic20-too-long 'free -[0-9]* bytes   (TOO BIG)' mapcheck/toobig.p8 -target vic20 -nooverlays
unfit c64-overlay-too-large 'overlay 1 .*(TOO BIG)' mapcheck/toobig.p8 -target c64

# the tool's other reports must at least run, and a comparison of a map with itself
# has nothing to say
if [ -f "$work/c64/sizes.p8map" ]; then
    m=$work/c64/sizes.p8map
    for options in "" "--vars" "--modules" "--json" "--block main" "--map --min-free 100"; do
        if ! $size "$m" $options > "$work/report" 2>&1; then
            echo "p8size $options: $(head -2 "$work/report")"; bad=$((bad + 1))
        fi
    done
    if [ "$($size "$m" "$m" | wc -l | tr -d ' ')" != 5 ]; then
        echo "p8size: a map compared with itself"; bad=$((bad + 1))
    fi
    if $size "$m" --map --min-free 60000 > /dev/null 2>&1; then
        echo "p8size --min-free: no error with less room than asked for"; bad=$((bad + 1))
    fi
fi

echo "program maps: $good as expected, $bad wrong, $skipped without their assembler"
[ "$bad" = 0 ]
