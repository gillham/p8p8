#!/bin/sh
# What p8p8's library has changed in upstream's modules for the C64 and the C128 (the
# copies in lib/targets/c64 and c128): each program of tests/c64lib is built for both
# machines and run in VICE, and what it prints is printed.  The Makefile compares with
# tests/expected/c64libcheck.txt.
#
# Usage: tests/c64libcheck.sh <p8c>         (needs 64tass, x64sc and x128 in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_c64lib.XXXXXX")
trap 'rm -rf "$work"' EXIT

run() {     # run <emulator> <directory> <name>: the program's screen, printed
    address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$2/$3.vice-mon-list")
    printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\n' "$address" > "$2/mon.txt"
    rm -f "$2/screen.bin"
    (cd "$2" && exec $1 -console -warp -limitcycles 900000000 -moncommands mon.txt \
        -autostartprgmode 1 -autostart $3.prg > vice.log 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 60 ] && [ ! -s "$2/screen.bin" ]; do n=$((n + 1)); /bin/sleep 1; done
    pkill -P $emulator 2> /dev/null
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    python3 -c "
import os, sys
if not os.path.exists(sys.argv[1]):
    print('(the program did not end)')
    sys.exit(0)
data = open(sys.argv[1], 'rb').read()
for row in range(0, len(data), 40):
    line = ''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) for c in data[row:row + 40]).rstrip()
    if line and not line.startswith(('READY', 'RUN', 'LOAD', 'SEARCH')) and '*' not in line and 'BYTES FREE' not in line and 'COMMODORE' not in line:
        print(line.lower())" "$2/screen.bin"
}

for f in tests/c64lib/*.p8; do
    name=$(basename "$f" .p8)
    for target in c64 c128; do
        emulator_name=x64sc
        [ $target = c128 ] && emulator_name=x128
        mkdir -p "$work/$target"
        echo "-- $name, $target"
        "$p8c" -lib "$lib" -target $target -out "$work/$target" "$f" || exit 1
        run $emulator_name "$work/$target" $name
    done
done
