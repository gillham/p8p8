#!/bin/sh
# The Plus/4 target, against the C64: each program is built by p8c for both machines and
# run in VICE without a window (xplus4 and x64sc), and the text screens they leave are
# compared.  Both have 40 columns by 25 lines and the same screen codes, and the 6502
# code is the same generator's, which the C64's suites try: this one is about the
# target, its start and end, its text screen and the library on it.
#
# Empty lines are left out of both screens: after a line of exactly 40 characters the
# C64's KERNAL makes one of a new line, and the Plus/4's does not.
#
# A program that cannot be built for one of the machines (floats, which the Plus/4
# target does not have; one that reaches past $8000, where the Plus/4 reads its ROMs)
# is counted and is not a failure.  Where the Plus/4's right answer is another than
# the C64's, tests/plus4/<name>.screen has it (the screen as text).
#
# PLUS4CMP_TARGET=plus4ram builds for that target (the program with the ROMs switched
# out, up to $fd00); tests/plus4ram/<name>.screen is then where a screen of its own is.
#
# Usage: tests/plus4cmp.sh <p8c> <program.p8>...      (needs 64tass, xplus4 and x64sc)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
target=${PLUS4CMP_TARGET:-plus4}
here=$(cd "$(dirname "$0")" && pwd)
cycles=${PLUS4CMP_CYCLES:-400000000}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_plus4.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/c64" "$work/plus4"

run() {     # run <directory> <name> <emulator...> -- <first> <last>: the screen as text in <name>.txt
    dir=$1; name=$2; emu=$3; first=$4; last=$5
    address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$dir/$name.vice-mon-list")
    rm -f "$dir/screen.bin" "$dir/$name.txt"
    [ -n "$address" ] || return
    printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 %s %s"\n' "$address" "$first" "$last" > "$dir/mon.txt"
    (cd "$dir" && exec $emu -console -sounddev dummy -warp -limitcycles "$cycles" -moncommands mon.txt \
        -autostartprgmode 1 -autostart "$name.prg" > vice.log 2>&1 < /dev/null) &
    emulator=$!
    # the monitor stays open after the breakpoint: wait for the screen, then stop the emulator
    while kill -0 $emulator 2> /dev/null && [ "$(cat "$dir/screen.bin" 2> /dev/null | wc -c | tr -d ' ')" != 1000 ]; do
        /bin/sleep 0.2
    done
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    [ -f "$dir/screen.bin" ] || return
    python3 -c "
import sys
data = open(sys.argv[1], 'rb').read()
for row in range(0, 1000, 40):
    print(''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) if (c & 0x7f) < 0x60 else '#' for c in data[row:row + 40]).rstrip())
" "$dir/screen.bin" | grep -v '^$' > "$dir/$name.txt"
}

same=0
differ=0
unbuilt=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    rm -f "$work/c64/$name.prg" "$work/plus4/$name.prg"
    if ! "$p8c" -lib "$lib" -target "$target" -out "$work/plus4" "$f" > "$work/plus4.err" 2>&1 || [ ! -f "$work/plus4/$name.prg" ]; then
        unbuilt=$((unbuilt + 1))
        [ -n "$PLUS4CMP_VERBOSE" ] && echo "not built: $f: $(grep -v warning "$work/plus4.err" | head -1 | cut -c1-110)"
        continue
    fi
    run "$work/plus4" "$name" xplus4 0c00 0fe7
    expected="$here/$target/$name.screen"
    if [ ! -f "$expected" ]; then
        if ! "$p8c" -lib "$lib" -target c64 -out "$work/c64" "$f" > "$work/c64.err" 2>&1 || [ ! -f "$work/c64/$name.prg" ]; then
            unbuilt=$((unbuilt + 1))
            [ -n "$PLUS4CMP_VERBOSE" ] && echo "not built for the C64: $f"
            continue
        fi
        run "$work/c64" "$name" x64sc 0400 07e7
        expected="$work/c64/$name.txt"
    fi
    if [ -f "$expected" ] && [ -f "$work/plus4/$name.txt" ] && cmp -s "$expected" "$work/plus4/$name.txt"; then
        same=$((same + 1))
        echo "ok: $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        if [ -f "$work/plus4/$name.txt" ] && [ -f "$expected" ]; then
            diff "$expected" "$work/plus4/$name.txt" | head -6
        else
            echo "   (a program did not come to its end)"
        fi
        [ -n "$PLUS4CMP_KEEP" ] && cp "$work/plus4/$name.txt" "$PLUS4CMP_KEEP/$name.screen" 2> /dev/null
    fi
done
echo "$target comparison (xplus4, against the C64 in x64sc): $same the same, $differ different, $unbuilt not built"
[ $differ -eq 0 ]
