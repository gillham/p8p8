#!/bin/sh
# The MEGA65's own library modules (tests/m65lib/*.p8): each program is built for the
# mega65 target as 45GS02 code and as 6502 code, run in xmega65 (Xemu) without a
# window, and what it leaves on the text screen is printed (make m65lib compares that
# with tests/expected/m65lib.txt).
#
# Then tests/m65start/names.p8, started as a user starts a program: from a disk, by
# BASIC's LOAD (a one-line BASIC program that xmega65 types in), which leaves the
# KERNAL's bank for file names at 1; the disk's directory is printed after it.
#
# Usage: tests/m65lib.sh <p8c> <file.p8>...
# Needs 64tass, xmega65, python3 and VICE's c1541 in the path.  M65LIB_SECONDS: how long a program may run (30).
# M65LIB_MODEL: the board xmega65 is to be (its -model: 1, 2 and 64 have no attic RAM).
p8c=$1
shift
lib=${P8P8_LIB:-lib}
seconds=${M65LIB_SECONDS:-30}
model=${M65LIB_MODEL:+-model $M65LIB_MODEL}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_m65lib.XXXXXX")
trap 'rm -rf "$work"' EXIT
# what files.p8 reads: two files in a directory that stands for the SD card, and an
# empty disk image in drive 8 for what it saves
mkdir -p "$work/sd"
python3 -c "
import sys
open(sys.argv[1] + '/DATA.BIN', 'wb').write(bytes((i * 7 + 3) & 255 for i in range(70000)))
open(sys.argv[1] + '/SMALL.BIN', 'wb').write(bytes(range(200)))" "$work/sd"
for f in "$@"; do
    name=$(basename "$f" .p8)
    for cpu in 45gs02 6502; do
        echo "== $name ($cpu)"
        rm -f "$work/$name.prg" "$work/$name.scr"
        if ! "$p8c" -target mega65 -D "prog8_exit_noreset:=1" -lib "$lib" -cpu "$cpu" -out "$work" "$f" > "$work/err" 2>&1 || [ ! -f "$work/$name.prg" ]; then
            echo "(does not build)"
            grep -v '^$' "$work/err" | head -4 | cut -c1-200
            continue
        fi
        rm -f "$work/save.d81"
        c1541 -format "save,p8" d81 "$work/save.d81" > /dev/null 2>&1
        (cd "$work" && timeout "$seconds" xmega65 -headless -sleepless -besure $model -hdosvirt -hdosdir "$work/sd" \
            -8 "$work/save.d81" -prg "$name.prg" -prgexit \
            -dumpscreen "$name.scr" > "$name.log" 2>&1 < /dev/null)
        if [ -f "$work/$name.scr" ]; then
            # (from the RUN on when the program left the screen as it was; without the
            # cursor, the READY lines and the blank ones)
            if grep -q '^ RUN:' "$work/$name.scr"; then
                sed -n '/^ RUN:/,$p' "$work/$name.scr" | sed 1d
            else
                cat "$work/$name.scr"
            fi | sed 's/{\$A0}//g' | grep -v '^READY' | grep -v '^ *$'
        else
            echo "(no screen: the program did not come back)"
        fi
    done
done
# a program started by BASIC's LOAD, and the names of the files it made
for cpu in 45gs02 6502; do
    echo "== names, started by LOAD ($cpu)"
    rm -rf "$work/start"
    mkdir -p "$work/start"
    if ! "$p8c" -target mega65 -lib "$lib" -cpu "$cpu" -out "$work/start" tests/m65start/names.p8 > "$work/err" 2>&1; then
        echo "(does not build)"
        continue
    fi
    printf '10 LOAD"NAMES",8\n' > "$work/start/start.bas"
    (cd "$work/start" && c1541 -format "start,p8" d81 disk.d81 -write names.prg names > /dev/null 2>&1
     xmega65 -headless -sleepless -besure $model -8 disk.d81 -importbas start.bas -dumpscreen screen.txt > run.log 2>&1 < /dev/null &
     emulator=$!
     n=0
     while [ $n -lt 25 ]; do n=$((n + 1)); /bin/sleep 1; done
     kill -TERM $emulator 2> /dev/null
     wait $emulator 2> /dev/null)
    sed 's/{\$A0}//g' "$work/start/screen.txt" 2> /dev/null | grep -E '^(TRUE|FALSE)'
    (cd "$work/start" && c1541 -attach disk.d81 -dir 2> /dev/null) | grep -E '^[0-9]+ +"' | sed 's/  *$//'
done
