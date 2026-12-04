#!/bin/sh
# Overlays on the TRS-80 Model 4 with 128 KB: programs of tests/overlay that the other
# machines run (those with two overlays), those of tests/m4overlay and the Spectrum's
# program with floats are built for the trs80m4 target (as tests/z80/trs80gp-m4.properties
# has it) and run from a disk in trs80gp by tests/m4disk.sh, with their overlay files
# beside them; what they print is printed.  Then one program with -nooverlays, one
# without the optimiser, what a program says on a machine of 64 KB and without its
# overlay files, and a program run twice (it gives its banks back).
# The Makefile compares with tests/expected/m4overlay.txt.
#
# Usage: tests/m4overlay.sh <p8c>       (needs z88dk and trs80gp: Z88DK, TRS80GP)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_m4overlay.XXXXXX")
trap 'rm -rf "$work"' EXIT

build() {
    file=$1
    shift
    name=$(basename "$file" .p8)
    rm -f "$work/$name".*
    "$p8c" -lib "$lib" -srcdirs "$lib/targets/trs80m4" -target "$here/z80/trs80gp-m4.properties" "$@" -out "$work" "$file" > "$work/err" 2>&1 \
        || { cat "$work/err"; return 1; }
    grep '^  overlay' "$work/err" | sed 's/ *\$.*//'
}
run() {
    build "$@" || return
    name=$(basename "$1" .p8)
    "$here/m4disk.sh" "$work/$name.cmd" $(ls "$work/$name".ov? 2> /dev/null)
}

for program in overlays words listed; do
    echo "-- $program"
    run "$here/overlay/$program.p8" -meminfo
done
echo "-- calls"
run "$here/m4overlay/calls.p8" -meminfo
echo "-- ovfloats"
run "$here/zxoverlay/ovfloats.p8" -meminfo
echo "-- calls, without overlays"
run "$here/m4overlay/calls.p8" -nooverlays -meminfo
echo "-- calls, not optimised"
run "$here/m4overlay/calls.p8" -noopt
# (these with the target as it is: the program goes back to the DOS, and the screen is read)
rm -f "$work"/calls.*
"$p8c" -lib "$lib" -target trs80m4 -out "$work" "$here/m4overlay/calls.p8" > "$work/err" 2>&1 || cat "$work/err"
echo "-- calls on a machine of 64 KB"
M4DISK_OPTIONS="-mem 64" M4DISK_SCREEN=1 "$here/m4disk.sh" "$work/calls.cmd" "$work/calls.ov1" "$work/calls.ov2" | grep "This program"
echo "-- calls without its second overlay file"
M4DISK_SCREEN=1 "$here/m4disk.sh" "$work/calls.cmd" "$work/calls.ov1" | grep "This program"
echo "-- calls twice, back at the DOS each time"
M4DISK_AGAIN=1 M4DISK_SCREEN=1 "$here/m4disk.sh" "$work/calls.cmd" "$work/calls.ov1" "$work/calls.ov2" | grep -c "^820 610"
