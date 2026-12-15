#!/bin/sh
# The REU's driver (lib/common/shared_reu.p8): tests/reu/driver.p8 is built for the C64
# and run in x64sc with every size of REU that VICE has, 128 KB to 16 MB, and without
# one, then for the C128 in x128 with 512 KB.  What it prints is printed: the size
# found, how many of the bytes that finding it works with were changed (0), and the
# copies.  The Makefile compares with tests/expected/reucheck.txt.
#
# Then the regions (the xmem module): tests/reu/regions.p8 with some sizes and without
# an REU; withoverlays.p8 and full.p8, programs with overlays, where the area starts at
# 0 and where it starts at $080000; and leave.p8, whose REU VICE writes to a file that
# tools/reucat.py reads; and containers.p8, the stream and the stack of rectangles.
#
# pages.p8 is the cache of pages.  The X16 runs the same modules on its banked RAM, in
# x16emu, the MEGA65 on its attic RAM in xmega65, and the C128 without an REU on its
# RAM bank 1.  none.p8 is for a machine without extended memory (the PET, in xpet).
#
# Usage: tests/reucheck.sh <p8c>         (needs 64tass, x64sc, x128, xpet, x16emu and xmega65 in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_reu.XXXXXX")
trap 'rm -rf "$work"' EXIT

screen_range="0400 07e7"     # where the machine's screen is (the PET's: 8000 83e7)
run() {     # run <emulator> <directory> <name> [options of the emulator]
    emulator_name=$1; dir=$2; name=$3; shift 3
    address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$dir/$name.vice-mon-list")
    printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 %s"\n' "$address" "$screen_range" > "$dir/mon.txt"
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
    if line.startswith(('SIZE', 'DETECT', 'ACROSS', 'SWAP', 'FILL', 'MEMORY', 'RECT', 'NOTHING', 'DONE', 'BASE', 'SCRATCH',
                        'KEPT', 'NEXT', 'ITS OWN', 'TOO MUCH', 'THE REU', 'NEEDS', 'RELEASED', 'FOUND', 'INIT', 'WITH',
                        'FULL', 'STREAM', 'RECTS', 'BUILD', 'PAGES', 'NONE', 'NO EXT', 'XMEM', 'BANK 1', 'ENTRY', '?')) or (line and line[0].isdigit()):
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

# regions by name
mkdir -p "$work/regions"
"$p8c" -lib "$lib" -target c64 -out "$work/regions" tests/reu/regions.p8 || exit 1
for size in 128 512 1024 2048 16384; do
    echo "-- regions, c64, $size KB"
    run x64sc "$work/regions" regions -reu -reusize $size
done
echo "-- regions, c64, no REU"
run x64sc "$work/regions" regions +reu
mkdir -p "$work/regions128"
"$p8c" -lib "$lib" -target c128 -out "$work/regions128" tests/reu/regions.p8 || exit 1
echo "-- regions, c128, 2048 KB"
run x128 "$work/regions128" regions -reu -reusize 2048
# with overlays
for program in withoverlays full; do
    mkdir -p "$work/$program"
    "$p8c" -lib "$lib" -target c64 -out "$work/$program" tests/reu/$program.p8 || exit 1
    for size in 512 2048; do
        echo "-- $program, c64, $size KB"
        run x64sc "$work/$program" $program -reu -reusize $size -devicebackend8 1 -fs8 "$work/$program" +drive8truedrive -trapdevice8
    done
done
# the containers
mkdir -p "$work/containers" "$work/containers128"
"$p8c" -lib "$lib" -target c64 -out "$work/containers" tests/reu/containers.p8 || exit 1
"$p8c" -lib "$lib" -target c128 -out "$work/containers128" tests/reu/containers.p8 || exit 1
for size in 512 2048; do
    echo "-- containers, c64, $size KB"
    run x64sc "$work/containers" containers -reu -reusize $size
done
echo "-- containers, c128, 512 KB"
run x128 "$work/containers128" containers -reu -reusize 512
# the constant for "the program has overlays": with overlays xmem is used, with
# -nooverlays nothing of it is in the program (the assembly does not name reserve)
mkdir -p "$work/build1" "$work/build2"
"$p8c" -lib "$lib" -target c64 -out "$work/build1" tests/reu/buildconst.p8 || exit 1
"$p8c" -lib "$lib" -target c64 -nooverlays -out "$work/build2" tests/reu/buildconst.p8 || exit 1
echo "-- buildconst, c64, with overlays"
run x64sc "$work/build1" buildconst -reu -reusize 512 -devicebackend8 1 -fs8 "$work/build1" +drive8truedrive -trapdevice8
grep -q p8s_reserve "$work/build1/buildconst.asm" && echo "xmem is in the program"
echo "-- buildconst, c64, -nooverlays, no REU"
run x64sc "$work/build2" buildconst +reu
grep -q p8s_reserve "$work/build2/buildconst.asm" || echo "xmem is not in the program"
# overlays that are in the REU already: a first run with the file, which VICE ends by
# itself and writes the REU's image; a second with that image and no file; and one
# with a byte of an overlay changed in the image, which goes to the disk again
mkdir -p "$work/again" "$work/again/empty"
"$p8c" -lib "$lib" -target c64 -out "$work/again" tests/overlay/waiting.p8 || exit 1
address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$work/again/waiting.vice-mon-list")
printf 'trace exec %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\n' "$address" > "$work/again/mon.txt"
again() {       # again <image> <directory of drive 8>
    rm -f "$work/again/screen.bin"
    (cd "$work/again" && exec x64sc -console -warp -reu -reusize 512 -reuimage "$1" -reuimagerw -devicebackend8 1 -fs8 "$2" \
        +drive8truedrive -trapdevice8 -limitcycles ${again_cycles:-60000000} -moncommands mon.txt \
        -autostartprgmode 1 -autostart waiting.prg > vice.log 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 60 ] && kill -0 $emulator 2> /dev/null; do n=$((n + 1)); /bin/sleep 1; done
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
    if line and (line[0].isdigit() or line[0] == '?'):
        print(line)" "$work/again/screen.bin"
}
echo "-- overlays, first run: from the file"
again reu.img "$work/again"
echo "-- overlays, second run: the REU as it was left, no file"
again reu.img "$work/again/empty"
echo "-- overlays, a byte of one changed in the REU, no file"
python3 -c "
import sys
d = bytearray(open(sys.argv[1], 'rb').read()); d[0x1005] ^= 0xff; open(sys.argv[2], 'wb').write(d)" "$work/again/reu.img" "$work/again/bad.img"
again bad.img "$work/again/empty"
# pages: more than there are slots, on the REU
mkdir -p "$work/pages"
"$p8c" -lib "$lib" -target c64 -out "$work/pages" tests/reu/pages.p8 || exit 1
echo "-- pages, c64, 512 KB"
run x64sc "$work/pages" pages -reu -reusize 512
# the Commander X16: the same modules on its banked RAM (regions, the containers, pages
# in place, and regions beside overlays, which are banks of their own)
x16() {         # x16 <name>
    mkdir -p "$work/x16"
    "$p8c" -lib "$lib" -target cx16 -out "$work/x16" tests/reu/$1.p8 2> /dev/null || exit 1
    echo "-- $1, cx16"
    (cd "$work/x16" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy x16emu -prg $1.prg -run -warp -echo iso > screen.txt 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 10 ]; do n=$((n + 1)); /bin/sleep 1; done
    pkill -P $emulator 2> /dev/null
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    tr -d '\000\r' < "$work/x16/screen.txt" | sed 's/\\X[0-9A-F][0-9A-F]//g' | sed 's/ *$//' \
        | grep -a -E '^(XMEM|SCRATCH|KEPT|NEXT|TOO MUCH|THE BANKED|RELEASED|STREAM|RECTS|PAGES|WITH|DONE)'
}
x16 xregions
x16 containers
x16 pages
x16 withoverlays
# the MEGA65: the same on its attic RAM, in xmega65
for program in xregions containers pages cross; do
    mkdir -p "$work/m65"
    "$p8c" -lib "$lib" -target mega65 -out "$work/m65" tests/reu/$program.p8 || exit 1
    echo "-- $program, mega65"
    (cd "$work/m65" && rm -f screen.txt && timeout 90 xmega65 -headless -sleepless -besure -prg $program.prg -prgexit \
        -dumpscreen screen.txt > run.log 2>&1 < /dev/null)
    sed -n '/ RUN:/,$p' "$work/m65/screen.txt" | sed 's/{\$A0}//g' | sed 's/ *$//' \
        | grep -E '^(XMEM|SCRATCH|KEPT|NEXT|TOO MUCH|THE ATTIC|RELEASED|STREAM|RECTS|PAGES|CROSS|DONE)'
done
# the C128 without an REU: its second 64 KB, RAM bank 1
mkdir -p "$work/bank1"
for program in xregions pages; do
    "$p8c" -lib "$lib" -target c128 -out "$work/bank1" tests/reu/$program.p8 || exit 1
    echo "-- $program, c128, no REU (bank 1)"
    run x128 "$work/bank1" $program +reu
done
# a machine without extended memory (the PET): the same modules, with nothing behind them
mkdir -p "$work/none"
"$p8c" -lib "$lib" -target pet32 -out "$work/none" tests/reu/none.p8 || exit 1
echo "-- none, pet32"
screen_range="8000 83e7"
run xpet "$work/none" none -model 4032
screen_range="0400 07e7"
# the REU's image, read on the host (the emulator writes it when it ends by itself)
mkdir -p "$work/leave"
"$p8c" -lib "$lib" -target c64 -out "$work/leave" tests/reu/leave.p8 || exit 1
for size in 512 2048; do
    echo "-- leave, c64, $size KB: the image"
    rm -f "$work/leave/reu.img"
    (cd "$work/leave" && exec x64sc -console -warp -reu -reusize $size -reuimage reu.img -reuimagerw -limitcycles 30000000 \
        -autostartprgmode 1 -autostart leave.prg > vice.log 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt 60 ] && kill -0 $emulator 2> /dev/null; do n=$((n + 1)); /bin/sleep 1; done
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    python3 tools/reucat.py "$work/leave/reu.img"
    python3 tools/reucat.py "$work/leave/reu.img" note
done
# a file that is not this program's overlays (the C64's loader looks beside the program,
# then in the root of the disk, which VICE's directory as a drive does not have): one of
# another build, of the same length; a text file; and the right one cut short
mkdir -p "$work/again/other" "$work/again/text" "$work/again/short"
python3 -c "
import sys
d = bytearray(open(sys.argv[1] + '/waiting.non', 'rb').read())
e = bytearray(d); e[len(e) // 2] ^= 0xff; open(sys.argv[1] + '/other/waiting.non', 'wb').write(e)
open(sys.argv[1] + '/text/waiting.non', 'wb').write(b'not an overlay.\r\n')
open(sys.argv[1] + '/short/waiting.non', 'wb').write(d[:len(d) // 2])
for name in ('new1.img', 'new2.img', 'new3.img'):
    open(sys.argv[1] + '/' + name, 'wb').write(bytes(512 * 1024))" "$work/again"
echo "-- overlays, the file of another build"
again new1.img "$work/again/other"
echo "-- overlays, a text file under the name"
again new2.img "$work/again/text"
echo "-- overlays, the file cut short"
again new3.img "$work/again/short"
# RUN again after a load that failed: the program is still in memory, and has to try
# again (it took the overlays for loaded, and called into an empty window).  RUN is
# typed by the monitor when the program ends; the screen is the one at its second end.
address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$work/again/waiting.vice-mon-list")
printf 'trace exec %s\ncommand 1 "keybuf run\\\\x0d"\nbreak exec %s\ncommand 2 "bsave \\"screen.bin\\" 0 0400 07e7"\nignore 2 1\n' "$address" "$address" > "$work/again/mon.txt"
python3 -c "
import sys
open(sys.argv[1] + '/new4.img', 'wb').write(bytes(512 * 1024))" "$work/again"
echo "-- overlays, no file, and RUN again"
again_cycles=100000000
again new4.img "$work/again/empty"
# a program that uses BASIC's zero page (no %zeropage basicsafe) cannot go back to
# BASIC: when it cannot load its overlays it says so, waits for a key and resets.
# The screen where it waits, a key from the monitor, and whether the reset came.
mkdir -p "$work/reset/empty"
sed 's/^%zeropage basicsafe//' tests/overlay/waiting.p8 > "$work/reset/waiting.p8"
"$p8c" -lib "$lib" -target c64 -out "$work/reset" "$work/reset/waiting.p8" || exit 1
address=$(awk '$3 == ".p8_overlay:wait_key" { print $2 }' "$work/reset/waiting.vice-mon-list")
printf 'trace exec %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\ntrace exec %s\ncommand 2 "keybuf x"\nbreak exec fce2\ncommand 3 "bsave \\"reset.bin\\" 0 0400 07e7"\nignore 3 1\n' "$address" "$address" > "$work/reset/mon.txt"
python3 -c "
import sys
open(sys.argv[1] + '/new.img', 'wb').write(bytes(512 * 1024))" "$work/reset"
echo "-- overlays, no file, a program that is not basicsafe"
(cd "$work/reset" && exec x64sc -console -warp -reu -reusize 512 -reuimage new.img -devicebackend8 1 -fs8 "$work/reset/empty" \
    +drive8truedrive -trapdevice8 -limitcycles 80000000 -moncommands mon.txt \
    -autostartprgmode 1 -autostart waiting.prg > vice.log 2>&1 < /dev/null) &
emulator=$!
n=0
while [ $n -lt 60 ] && kill -0 $emulator 2> /dev/null && [ ! -s "$work/reset/reset.bin" ]; do n=$((n + 1)); /bin/sleep 1; done
kill $emulator 2> /dev/null
wait $emulator 2> /dev/null
python3 -c "
import os, sys
if not os.path.exists(sys.argv[1] + '/screen.bin'):
    print('(the program did not wait for a key)')
    sys.exit(0)
data = open(sys.argv[1] + '/screen.bin', 'rb').read()
for row in range(0, len(data), 40):
    line = ''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) for c in data[row:row + 40]).rstrip()
    if line and (line[0] == '?' or line.startswith('PRESS')):
        print(line)
print('after the key: the machine was reset' if os.path.exists(sys.argv[1] + '/reset.bin') else 'after the key: no reset')" "$work/reset"
