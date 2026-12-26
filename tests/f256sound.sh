#!/bin/sh
# The F256's sound generators: tests/f256/sound.p8 is built and run in MAME's F256K,
# which records what is played, and tests/snessound.py says what is in the recording.
# The Makefile compares with tests/expected/f256sound.txt.
#
# Usage: tests/f256sound.sh <p8c>
#        (what tests/f256run.sh needs: F256_MAME, F256_ROMS, F256_SDCARD)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$F256_MAME" ] || [ -z "$F256_ROMS" ] || [ -z "$F256_SDCARD" ]; then
    echo "F256 sound: not run (F256_MAME, F256_ROMS and F256_SDCARD name the emulator, its ROMs and a card image)"
    exit 0
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_f256sound.XXXXXX")
trap 'rm -rf "$work"' EXIT
"$p8c" -lib "$lib" -target f256 -out "$work" "$here/f256/sound.p8" > "$work/build.log" 2>&1 || { head -3 "$work/build.log"; exit 1; }
F256_WAV="$work/out.wav" "$here/f256run.sh" "$work/sound.pgz" > "$work/run.out" 2>&1
[ -f "$work/out.wav" ] || { echo "no recording"; tail -2 "$work/run.out"; exit 1; }
python3 "$here/snessound.py" --center "$work/out.wav"
