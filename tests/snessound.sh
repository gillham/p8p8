#!/bin/sh
# The SNES target's sound: tests/snes/sound.p8 is built and run in MAME, which records
# what the sound chip plays, and tests/snessound.py says what is in the recording.
# The Makefile compares with tests/expected/snessound.txt.
#
# Usage: tests/snessound.sh <p8c>
#        (needs 64tass, mame, python3, and SNES_ROMS: a directory with MAME's ROM for snes)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$SNES_ROMS" ]; then
    echo "SNES sound: not run (SNES_ROMS names no directory with MAME's ROM for snes)"
    exit 0
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_snessound.XXXXXX")
trap 'rm -rf "$work"' EXIT
"$p8c" -lib "$lib" -target snes -out "$work" "$here/snes/sound.p8" > "$work/build.log" 2>&1 || { head -3 "$work/build.log"; exit 1; }
roms=$(cd "$SNES_ROMS" && pwd)
(cd "$work" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 120 "${P8P8_MAME:-mame}" snes \
    -rompath "$roms" -cart sound.sfc -video none -sound none -nothrottle -skip_gameinfo \
    -seconds_to_run 3 -wavwrite out.wav -cfg_directory cfg -nvram_directory nvram > mame.out 2>&1 < /dev/null) 2> /dev/null
[ -f "$work/out.wav" ] || { echo "no recording"; tail -2 "$work/mame.out"; exit 1; }
python3 "$here/snessound.py" "$work/out.wav"
