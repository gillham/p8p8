#!/bin/sh
# The keyboard scanner (lib/common/shared_keyboard.p8).  tests/keyboard/logic.p8 tries its
# shared part on a keyboard whose keys the test holds (tests/keyboard/double): built for
# the host and run there, and built for the C64 and run in x64sc, which must print the
# same (there with the scanner's inside in assembly).  tests/keyboard/c64on.p8 and
# vic20on.p8, c128on.p8 and plus4on.p8 turn the scanner on and off on the machine's own keyboard, with no key pressed (an emulator cannot be told to hold keys of the matrix: what a
# pressed key gives is tried by hand with tests/keyboard/show.p8).  The Makefile compares
# with tests/expected/keycheck.txt.  The X16's KERNAL tells a program of every key, so
# tests/keyboard/x16on.p8 can tell of keys as the KERNAL would, and does, in x16emu.
#
# Usage: tests/keycheck.sh <p8c>         (needs clang, 64tass, x64sc, xvic, x128, xplus4 and x16emu in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_key.XXXXXX")
trap 'rm -rf "$work"' EXIT

run() {     # run <directory> <name> [vic20|c128]: the program in the emulator, its screen printed
    emu=x64sc; screen="0400 07e7"; width=40
    if [ "$3" = vic20 ]; then emu="xvic -memory none"; screen="1e00 1ff9"; width=22; fi
    if [ "$3" = c128 ]; then emu=x128; fi
    if [ "$3" = plus4 ]; then emu="xplus4 -sounddev dummy"; screen="0c00 0fe7"; fi
    address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$1/$2.vice-mon-list")
    printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 %s"\n' "$address" "$screen" > "$1/mon.txt"
    rm -f "$1/screen.bin"
    (cd "$1" && exec $emu -console -warp -limitcycles 900000000 -moncommands mon.txt \
        -autostartprgmode 1 -autostart $2.prg > vice.log 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 60 ] && [ ! -s "$1/screen.bin" ]; do n=$((n + 1)); /bin/sleep 1; done
    pkill -P $emulator 2> /dev/null
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    python3 -c "
import os, sys
if not os.path.exists(sys.argv[1]):
    print('(the program did not end)')
    sys.exit(0)
data = open(sys.argv[1], 'rb').read()
width = int(sys.argv[2])
for row in range(0, len(data), width):
    line = ''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) for c in data[row:row + width]).rstrip()
    if line and not line.startswith(('READY', 'RUN', 'LOAD', 'SEARCH')) and '*' not in line and 'BYTES FREE' not in line:
        print(line.lower())" "$1/screen.bin" $width
}

mkdir -p "$work/host" "$work/c64" "$work/on" "$work/vic"
echo "-- logic, host"
"$p8c" -lib "$lib" -target llvm64 -srcdirs tests/keyboard/double -o "$work/host/logic" tests/keyboard/logic.p8 || exit 1
"$work/host/logic"
echo "-- logic, c64"
"$p8c" -lib "$lib" -target c64 -srcdirs tests/keyboard/double -out "$work/c64" tests/keyboard/logic.p8 || exit 1
run "$work/c64" logic
echo "-- the C64's keyboard, on and off"
"$p8c" -lib "$lib" -target c64 -out "$work/on" tests/keyboard/c64on.p8 || exit 1
run "$work/on" c64on
echo "-- the VIC-20's keyboard, on and off"
"$p8c" -lib "$lib" -target vic20 -out "$work/vic" tests/keyboard/vic20on.p8 || exit 1
run "$work/vic" vic20on vic20
echo "-- the C128's keyboard, on and off"
mkdir -p "$work/c128" "$work/x16"
"$p8c" -lib "$lib" -target c128 -out "$work/c128" tests/keyboard/c128on.p8 || exit 1
run "$work/c128" c128on c128
echo "-- the X16's keyboard, with keys"
"$p8c" -lib "$lib" -target cx16 -out "$work/x16" tests/keyboard/x16on.p8 || exit 1
(cd "$work/x16" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy x16emu -prg x16on.prg -run -warp -echo iso > screen.txt 2>&1 < /dev/null) &
emulator=$!
n=0
while [ $n -lt 30 ] && ! grep -a -q '^DONE' "$work/x16/screen.txt" 2> /dev/null; do n=$((n + 1)); /bin/sleep 1; done
pkill -P $emulator 2> /dev/null
kill $emulator 2> /dev/null
wait $emulator 2> /dev/null
tr -d '\000\r' < "$work/x16/screen.txt" | sed 's/\\X[0-9A-F][0-9A-F]//g' | sed 's/ *$//' \
    | grep -a -E '^(ON|A:|SHIFT|F1|PAUSE|FOUR|SPACE|OFF|DONE)' | tr 'A-Z' 'a-z'
echo "-- the Plus/4's keyboard, on and off"
mkdir -p "$work/plus4"
"$p8c" -lib "$lib" -target plus4 -out "$work/plus4" tests/keyboard/plus4on.p8 || exit 1
run "$work/plus4" plus4on plus4
