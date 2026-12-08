#!/bin/sh
# The REU's driver (lib/common/shared_reu.p8): tests/reu/driver.p8 is built for the C64
# and run in x64sc with every size of REU that VICE has, 128 KB to 16 MB, and without
# one, then for the C128 in x128 with 512 KB.  What it prints is printed: the size
# found, how many of the bytes that finding it works with were changed (0), and the
# copies.  The Makefile compares with tests/expected/reucheck.txt.
#
# Usage: tests/reucheck.sh <p8c>         (needs 64tass, x64sc and x128 in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_reu.XXXXXX")
trap 'rm -rf "$work"' EXIT

run() {     # run <emulator> <directory> <name> [options of the emulator]
    emulator_name=$1; dir=$2; name=$3; shift 3
    address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$dir/$name.vice-mon-list")
    printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\n' "$address" > "$dir/mon.txt"
    rm -f "$dir/screen.bin"
    (cd "$dir" && exec $emulator_name -console -warp "$@" -limitcycles 900000000 -moncommands mon.txt \
        -autostartprgmode 1 -autostart $name.prg > vice.log 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 60 ] && [ ! -s "$dir/screen.bin" ]; do n=$((n + 1)); /bin/sleep 1; done
    pkill -P $emulator 2> /dev/null     # (an emulator that is started by a script of its own)
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    python3 - "$dir/screen.bin" <<'PY'
import os, sys
if not os.path.exists(sys.argv[1]):
    print("(the program did not end)")
    sys.exit(0)
data = open(sys.argv[1], 'rb').read()
for row in range(0, len(data), 40):
    line = ''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) for c in data[row:row + 40]).rstrip()
    if line.startswith(('SIZE', 'DETECT', 'ACROSS', 'SWAP', 'FILL', 'MEMORY', 'RECT', 'NOTHING', 'DONE')):
        print(line)
PY
}

mkdir -p "$work/c64" "$work/c128"
"$p8c" -lib "$lib" -target c64 -out "$work/c64" tests/reu/driver.p8 || exit 1
"$p8c" -lib "$lib" -target c128 -out "$work/c128" tests/reu/driver.p8 || exit 1
for size in 128 256 512 1024 2048 4096 8192 16384; do
    echo "-- c64, $size KB"
    run x64sc "$work/c64" driver -reu -reusize $size
done
echo "-- c64, no REU"
run x64sc "$work/c64" driver +reu
echo "-- c128, 512 KB"
run x128 "$work/c128" driver -reu -reusize 512
echo "-- c128, no REU"
run x128 "$work/c128" driver +reu
