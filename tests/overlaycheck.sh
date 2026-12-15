#!/bin/sh
# Overlays on the Commander X16: tests/overlay/*.p8 are built with p8c (a loader, and a
# file with the main program and the overlays in it) and run in x16emu from the
# directory they were built in, as 65C02 code and as 65816 code (x16emu -c816 runs
# both); what they print is printed.  Then two of them for the C64 and the C128, where
# the overlays are in a RAM Expansion Unit (x64sc and x128 with one, the directory as
# drive 8), and for the MEGA65, where they are in far memory (xmega65, the file on a
# disk image).  overlays.p8 is also built for the PET, which has no overlays: one program.
# defers.p8 is built with -o under another name (other.prg), so that it also shows that
# the program asks for the file that was written.
# The Makefile compares with tests/expected/overlaycheck.txt.
#
# Usage: tests/overlaycheck.sh <p8c>         (needs 64tass, x16emu, x64sc, x128, xmega65 and c1541 in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
seconds=${OVERLAYCHECK_SECONDS:-8}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_overlay.XXXXXX")
trap 'rm -rf "$work"' EXIT

for cpu in 65c02 65816; do
    for program in overlays banks words subs listed data named libsub pointer defers waiting; do
        echo "-- $program, $cpu"
        out=$program
        [ $program = defers ] && out=other        # (-o: the files and what the program asks for)
        rm -rf "$work/$program"
        mkdir -p "$work/$program"
        "$p8c" -lib "$lib" -target cx16 -cpu $cpu -o "$work/$program/$out.prg" tests/overlay/$program.p8 || exit 1
        ls "$work/$program" | grep -E '\.(prg|non)$'
        (cd "$work/$program" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy x16emu -c816 -prg $out.prg -run -warp -echo iso \
            > screen.txt 2>&1 < /dev/null) &
        emulator=$!
        n=0
        while [ $n -lt "$seconds" ]; do n=$((n + 1)); /bin/sleep 1; done
        pkill -P $emulator 2> /dev/null     # (an emulator that is started by a script of its own)
        kill $emulator 2> /dev/null
        wait $emulator 2> /dev/null
        tr -d '\000\r' < "$work/$program/screen.txt" | sed 's/\\X[0-9A-F][0-9A-F]//g' \
            | grep -a '^[A-Z0-9-][A-Z0-9 -]*$' | grep -a -v '^LOADING\|^READY\|^RUN'
    done
done
# the C64 and the C128: overlays in a RAM Expansion Unit, the directory as drive 8
for machine in c64 c128; do
    emulator_name=x64sc
    [ $machine = c128 ] && emulator_name=x128
    for program in overlays words subs listed data named libsub pointer defers waiting; do
        echo "-- $program, $machine with an REU"
        out=$program
        [ $program = defers ] && out=other        # (-o: the files and what the program asks for)
        rm -rf "$work/$program"
        mkdir -p "$work/$program"
        "$p8c" -lib "$lib" -target $machine -o "$work/$program/$out.prg" tests/overlay/$program.p8 || exit 1
        ls "$work/$program" | grep -E '\.(prg|non)$'
        address=$(awk '$3 == ".p8_sys_startup:cleanup_at_exit" { print $2 }' "$work/$program/$out.vice-mon-list")
        printf 'break %s\ncommand 1 "bsave \\"screen.bin\\" 0 0400 07e7"\n' "$address" > "$work/$program/mon.txt"
        (cd "$work/$program" && exec $emulator_name -console -warp -reu -reusize 512 -devicebackend8 1 -fs8 "$PWD" \
            +drive8truedrive -trapdevice8 -limitcycles 600000000 -moncommands mon.txt \
            -autostartprgmode 1 -autostart $out.prg > vice.log 2>&1 < /dev/null) &
        emulator=$!
        n=0
        while [ $n -lt 60 ] && [ ! -s "$work/$program/screen.bin" ]; do n=$((n + 1)); /bin/sleep 1; done
        pkill -P $emulator 2> /dev/null     # (an emulator that is started by a script of its own)
        kill $emulator 2> /dev/null
        wait $emulator 2> /dev/null
        python3 - "$work/$program/screen.bin" <<'PY'
import os, sys
if not os.path.exists(sys.argv[1]):
    print("(the program did not end)")
    sys.exit(0)
data = open(sys.argv[1], 'rb').read()
for row in range(0, len(data), 40):
    line = ''.join(chr((c & 0x7f) + 0x40) if (c & 0x7f) < 0x20 else chr(c & 0x7f) for c in data[row:row + 40]).rstrip()
    if line and (line[0].isdigit() or line.startswith(('MAIN', 'HELLO', 'LISTED', 'DATA', 'NAMED', 'LIBSUB', 'POINTER', 'DEFERRED', '?'))):
        print(line)
PY
    done
done
# the MEGA65: overlays in memory beyond 64 KB, brought in by DMA; the file on a disk image
for cpu in 45gs02 6502; do
    for program in overlays words subs listed data named libsub pointer defers waiting; do
        echo "-- $program, mega65, $cpu"
        out=$program
        [ $program = defers ] && out=other        # (-o: the files and what the program asks for)
        rm -rf "$work/$program"
        mkdir -p "$work/$program"
        "$p8c" -lib "$lib" -target mega65 -cpu $cpu -o "$work/$program/$out.prg" tests/overlay/$program.p8 || exit 1
        ls "$work/$program" | grep -E '\.(prg|non)$'
        (cd "$work/$program" && c1541 -format "overlays,p8" d81 disk.d81 -write $out.non $out.non > c1541.log 2>&1 \
            && timeout 90 xmega65 -headless -sleepless -besure -8 disk.d81 -prg $out.prg -prgexit -dumpscreen screen.txt \
            > run.log 2>&1 < /dev/null)
        sed -n '/ RUN:/,$p' "$work/$program/screen.txt" | grep '^[0-9MHLDNP?]'
    done
done
# the GameTank: overlays are banks of the cartridge, and p8c writes the whole of it.
# (No emulator is run here: which banks hold something, the data that is in one of
# them beside its code, and where the machine starts.)
echo "-- cartridge, gametank: the banks of the cartridge"
mkdir -p "$work/gt"
"$p8c" -lib "$lib" -target gametank -varsgolden -out "$work/gt" tests/overlay/cartridge.p8 || exit 1
ls "$work/gt" | grep -E '\.(gtr|bin|non)$'
python3 - "$work/gt/cartridge.gtr" <<'PY'
import sys
data = open(sys.argv[1], 'rb').read()
print(len(data), "bytes")
for bank in range(128, 256):
    part = data[(bank - 128) * 0x4000:(bank - 127) * 0x4000]
    if part.strip(b'\xff').strip(b'\x00'):
        print("bank", bank, "has something in it")
print("bank 129 begins with", data[0x4000:0x4004].hex())
text = b"text in bank 129"
print("the string of the block in bank 129 is in bank", ", ".join(str(128 + k) for k in range(128) if text in data[k * 0x4000:(k + 1) * 0x4000]))
print("the reset vector is", hex(data[-4] | data[-3] << 8))
PY
# what the compiler says: an interrupt handler in an overlay (refused), assembly that calls
# into another overlay (a warning), and which blocks and subroutines -meminfo lists
mkdir -p "$work/said"
echo "-- handler: an interrupt handler in an overlay"
"$p8c" -lib "$lib" -target cx16 -out "$work/said" tests/overlay/handler.p8 2>&1 | grep -v "^building\|^ *$"
echo "-- asmcall: assembly that calls into an overlay"
"$p8c" -lib "$lib" -target cx16 -out "$work/said" tests/overlay/asmcall.p8 2>&1
echo "-- subs: what -meminfo lists in each overlay (without the sizes)"
"$p8c" -lib "$lib" -target cx16 -meminfo -out "$work/said" tests/overlay/subs.p8 2>&1 | grep '^  overlay\|^      ' | awk '{ if ($1 == "overlay") print $1, $2; else print "   ", $1 }'
echo "-- banks: what -overlayinfo says of each block (without the sizes)"
"$p8c" -lib "$lib" -target cx16 -overlayinfo -out "$work/said" tests/overlay/banks.p8 2>&1 | grep '^  [a-z]\|^      [a-z]' | grep -v "overlay's window" \
    | sed 's/^\( *[a-z_0-9.]*\) *[0-9]* */\1: /' | cut -c1-110
echo "-- overlays, for the X16 with -nooverlays: one program"
mkdir -p "$work/off"
"$p8c" -lib "$lib" -target cx16 -nooverlays -out "$work/off" tests/overlay/overlays.p8 || exit 1
ls "$work/off" | grep -E '\.(prg|non)$'
(cd "$work/off" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy x16emu -prg overlays.prg -run -warp -echo iso \
    > screen.txt 2>&1 < /dev/null) &
emulator=$!
n=0
while [ $n -lt "$seconds" ]; do n=$((n + 1)); /bin/sleep 1; done
pkill -P $emulator 2> /dev/null
kill $emulator 2> /dev/null
wait $emulator 2> /dev/null
tr -d '\000\r' < "$work/off/screen.txt" | sed 's/\\X[0-9A-F][0-9A-F]//g' \
    | grep -a '^[A-Z0-9-][A-Z0-9 -]*$' | grep -a -v '^LOADING\|^READY\|^RUN'
echo "-- overlays, for a machine without them (pet32): one program"
mkdir -p "$work/flat"
"$p8c" -lib "$lib" -target pet32 -out "$work/flat" tests/overlay/overlays.p8 || exit 1
ls "$work/flat" | grep -E '\.(prg|non)$'

# Where the X16's loader finds the program's file (-ovname, -ovpath; the loader's own
# search and its stamp).  The machine's disk is a directory with three in it: the
# program is in work, which is the current one.  "tool" is overlays.p8 and "old" is
# words.p8 built under the same names: a file of another build.
find_run() {        # the lines typed after RUN, if any
    printf 'LOAD"TOOL-X16.PRG"\nRUN\n%s' "$1" > "$work/find/type.bas"
    (cd "$work/find" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy x16emu -fsroot "$work/find/disk" -startin "$work/find/disk/work" \
        -bas type.bas -warp -echo iso > screen.txt 2>&1 < /dev/null) &
    emulator=$!
    n=0
    while [ $n -lt "$seconds" ]; do n=$((n + 1)); /bin/sleep 1; done
    pkill -P $emulator 2> /dev/null
    kill $emulator 2> /dev/null
    wait $emulator 2> /dev/null
    tr -d '\000\r' < "$work/find/screen.txt" | sed 's/\\X[0-9A-F][0-9A-F]//g' \
        | grep -a "^MAIN\|^77 \|^?CANNOT\|ANOTHER BUILD\|^ITS NAME"
}
find_disk() {
    rm -rf "$work/find/disk"
    mkdir -p "$work/find/disk/work" "$work/find/disk/dev" "$work/find/disk/else"
    cp "$work/find/tool/tool-x16.prg" "$work/find/disk/work/"
}
mkdir -p "$work/find/tool" "$work/find/old"
echo "-- finding the file: -o tool-x16.prg -ovname tool.non -ovpath //dev"
"$p8c" -lib "$lib" -target cx16 -o "$work/find/tool/tool-x16.prg" -ovname tool.non -ovpath //dev tests/overlay/overlays.p8 || exit 1
"$p8c" -lib "$lib" -target cx16 -o "$work/find/old/tool-x16.prg" -ovname tool.non tests/overlay/words.p8 || exit 1
ls "$work/find/tool" | grep -E '\.(prg|non)$'
echo "-- finding the file: only in the root"
find_disk
cp "$work/find/tool/tool.non" "$work/find/disk/"
find_run ""
echo "-- finding the file: only in the -ovpath directory"
find_disk
cp "$work/find/tool/tool.non" "$work/find/disk/dev/"
find_run ""
echo "-- finding the file: another build's beside the program, the right one in the root"
find_disk
cp "$work/find/old/tool.non" "$work/find/disk/work/"
cp "$work/find/tool/tool.non" "$work/find/disk/"
find_run ""
echo "-- finding the file: nowhere; asked, a wrong name, then the right one"
find_disk
cp "$work/find/tool/tool.non" "$work/find/disk/else/other.non"
find_run 'NOSUCH
//ELSE/:OTHER.NON
'
echo "-- finding the file: only another build's; asked, nothing typed"
find_disk
cp "$work/find/old/tool.non" "$work/find/disk/work/"
find_run '
'
echo "-- -ovname on the C64: the files, and the name in the program"
"$p8c" -lib "$lib" -target c64 -o "$work/find/old/tool-c64.prg" -ovname tool.non tests/overlay/overlays.p8 || exit 1
ls "$work/find/old" | grep -E 'c64\.prg$|\.non$'
grep -a -c 'TOOL\.NON' "$work/find/old/tool-c64.prg"
echo "-- -ovpath on the C64, -ovname with a directory, a name too long for the C64"
"$p8c" -lib "$lib" -target c64 -out "$work/said" -ovpath //dev tests/overlay/overlays.p8 2>&1 | grep -v "^building\|^ *$"
"$p8c" -lib "$lib" -target cx16 -out "$work/said" -ovname dev/tool.non tests/overlay/overlays.p8 2>&1 | grep -v "^building\|^ *$"
"$p8c" -lib "$lib" -target c64 -out "$work/said" -ovname a-very-long-name.non tests/overlay/overlays.p8 2>&1 | grep -v "^building\|^ *$"
# -ovnofallback: the file is looked for beside the program only.  The X16's loader does
# not look in the root and does not ask; the C64's program has no second name in it.
mkdir -p "$work/find/only"
echo "-- -ovnofallback on the X16: the file beside the program"
"$p8c" -lib "$lib" -target cx16 -o "$work/find/only/tool-x16.prg" -ovname tool.non -ovnofallback tests/overlay/overlays.p8 || exit 1
find_disk
cp "$work/find/only/tool-x16.prg" "$work/find/only/tool.non" "$work/find/disk/work/"
find_run ""
echo "-- -ovnofallback on the X16: the file only in the root"
find_disk
cp "$work/find/only/tool-x16.prg" "$work/find/disk/work/"
cp "$work/find/only/tool.non" "$work/find/disk/"
find_run ""
echo "-- -ovnofallback on the C64: whether the program has the root's name in it (without, with)"
"$p8c" -lib "$lib" -target c64 -o "$work/find/only/tool-c64.prg" -ovname tool.non -ovnofallback tests/overlay/overlays.p8 || exit 1
grep -a -c '//:TOOL\.NON' "$work/find/only/tool-c64.prg"
grep -a -c '//:TOOL\.NON' "$work/find/old/tool-c64.prg"
echo "-- -ovnofallback with -ovpath"
"$p8c" -lib "$lib" -target cx16 -out "$work/said" -ovnofallback -ovpath //dev tests/overlay/overlays.p8 2>&1 | grep -v "^building\|^ *$"
