#!/bin/sh
# The genesis target's sound: tests/genesis/sound.p8 is built and run in MAME, which
# records what the sound chips play, and tests/snessound.py says what is in the
# recording.  The Makefile compares with tests/expected/genesissound.txt.
#
# Usage: tests/genesissound.sh <p8c>
#        (needs vasmm68k_mot, vlink, mame and python3)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_genesissound.XXXXXX")
trap 'rm -rf "$work"' EXIT
"$p8c" -lib "$lib" -target genesis -out "$work" "$here/genesis/sound.p8" > "$work/build.log" 2>&1 || { head -3 "$work/build.log"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout -s KILL 120 "${P8P8_MAME:-mame}" genesis \
    -cart sound.gen -video none -sound none -nothrottle -skip_gameinfo \
    -seconds_to_run 4 -wavwrite out.wav -cfg_directory cfg -nvram_directory nvram > mame.out 2>&1 < /dev/null) 2> /dev/null
[ -f "$work/out.wav" ] || { echo "no recording"; tail -2 "$work/mame.out"; exit 1; }
python3 "$here/snessound.py" "$work/out.wav"
