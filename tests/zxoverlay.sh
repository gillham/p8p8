#!/bin/sh
# Overlays on the ZX Spectrum 128: the programs of tests/overlay that the other machines
# run (make overlaycheck) and those of tests/zxoverlay are built for the zxspectrum128
# target (as tests/z80/zx128mame.properties has it) and run in MAME's +2 by
# tests/zxrun.sh; what they print is printed.  The tape is loaded from the machine's
# menu, and the program loads its overlays from the tape itself.  Then one program
# with -nooverlays and one without the optimiser.
# The Makefile compares with tests/expected/zxoverlay.txt.
#
# Usage: tests/zxoverlay.sh <p8c>       (ZX_ROMS names the directory with the ROMs for
#                                        MAME: specpls2.zip, or specpls2/ with the files)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_zxoverlay.XXXXXX")
trap 'rm -rf "$work"' EXIT

run() {
    file=$1
    shift
    name=$(basename "$file" .p8)
    rm -f "$work/$name".*
    "$p8c" -lib "$lib" -srcdirs "$lib/targets/zxspectrum128" -target "$here/z80/zx128mame.properties" "$@" -out "$work" "$file" > "$work/err" 2>&1 \
        || { cat "$work/err"; return; }
    grep '^  overlay' "$work/err" | sed 's/ *\$.*//'
    ZX_MACHINE=specpls2 "$here/zxrun.sh" "$work/$name.tap"
}

for program in overlays words subs listed data named; do
    echo "-- $program"
    run "$here/overlay/$program.p8" -meminfo
done
for program in calls ovfloats ovdata; do
    echo "-- $program"
    run "$here/zxoverlay/$program.p8" -meminfo
done
echo "-- calls, without overlays"
run "$here/zxoverlay/calls.p8" -nooverlays -meminfo
echo "-- calls, not optimised"
run "$here/zxoverlay/calls.p8" -noopt
