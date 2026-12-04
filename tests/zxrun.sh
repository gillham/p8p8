#!/bin/sh
# Runs a ZX Spectrum tape file in MAME (a 48K Spectrum) and prints what the program
# printed.  The program must be built with tests/z80/zxmame.properties: its output then
# goes to a port as well, and it tells MAME when it ends (tests/zxrun.lua).  The tape is
# loaded as on the machine, with LOAD "".  ZX_ROMS names a directory that MAME finds
# the Spectrum's ROM in (spectrum/spectrum.rom).  No window opens.
#
# Usage: tests/zxrun.sh <program.tap>      (the exit status is 124 when it did not end)
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_zx.XXXXXX")
trap 'rm -rf "$dir"' EXIT
cp "$1" "$dir/prog.tap" || exit 2
(cd "$dir" && SDL_VIDEODRIVER=dummy ZX_OUT="$dir/out.txt" timeout "${ZX_TIMEOUT:-60}" \
    mame spectrum ${ZX_ROMS:+-rompath "$ZX_ROMS"} -cassette prog.tap -nothrottle -video none -sound none \
    -skip_gameinfo -autoboot_script "$here/zxrun.lua" < /dev/null > mame.log 2>&1)
status=$?
[ -f "$dir/out.txt" ] && cat "$dir/out.txt"
if [ -f "$dir/out.txt" ] && tail -1 "$dir/out.txt" | grep -q '^(not ended)$'; then status=124; fi
exit $status
