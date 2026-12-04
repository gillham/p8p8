#!/bin/sh
# The zxspectrum target's screen routines (tests/zxscreen/screen.p8), run in MAME by
# tests/zxrun.sh: what the program prints is what it read back from the screen.
#
# Usage: tests/zxscreen.sh <p8c>        (ZX_ROMS names the directory with the ROM for MAME)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_zxscreen.XXXXXX")
trap 'rm -rf "$work"' EXIT
"$p8c" -lib "$lib" -srcdirs "$lib/targets/zxspectrum" -target "$here/z80/zxmame.properties" -out "$work" "$here/zxscreen/screen.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
"$here/zxrun.sh" "$work/screen.tap"
