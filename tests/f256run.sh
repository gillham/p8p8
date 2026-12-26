#!/bin/sh
# Runs a program for the Foenix F256 (a .pgz from p8c -target f256, with its label list
# beside it) in MAME's F256K and prints what it printed.  No window opens.
#
# The machine is not in the MAME that is distributed; the environment says where things are:
#   F256_MAME    the MAME that has the f256k machine
#   F256_ROMS    the directory with its ROM set (f256k.zip)
#   F256_SDCARD  an SD card image with a FAT32 partition (it is copied; the copy gets the
#                program, as t.pgz)
# The kernel's "pexec" loads the program: SuperBASIC's "/- t" is typed for it.
#
# F256_FILES names more files for the card, separated by spaces (each under its own name).
# F256_KEYS are typed while the program runs (at F256_KEYS_AT seconds, 4 by default).
# F256_SCREEN names a file that gets the text screen as it is at the end.
# F256_WAV names a file that gets what the machine played (MAME's recording).
# F256_SNAP names a file that gets a picture of the screen (a .png) as it is after
# F256_SNAP_AT seconds of the machine's time.
#
# Usage: tests/f256run.sh <program.pgz>      (needs mtools; the exit status is 124 when it did not end)
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$F256_MAME" ] || [ -z "$F256_ROMS" ] || [ -z "$F256_SDCARD" ]; then
    echo "f256run: F256_MAME, F256_ROMS and F256_SDCARD must name the emulator, its ROMs and an SD card image" >&2
    exit 2
fi
dir=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_f256.XXXXXX")
trap 'rm -rf "$dir"' EXIT
cp "$F256_SDCARD" "$dir/sd.img" || exit 2
printf 'drive f: file="%s/sd.img" partition=1 exclusive\n' "$dir" > "$dir/mtools.rc"
MTOOLSRC="$dir/mtools.rc" mcopy -n -o "$1" f:t.pgz || exit 2
for extra in $F256_FILES; do
    MTOOLSRC="$dir/mtools.rc" mcopy -n -o "$extra" f: || exit 2
done
labels="${1%.pgz}.vice-mon-list"
address() { awk -v l="$1" '$3 == l { print "0x" $2 }' "$labels" 2> /dev/null; }
cp "$1" "$dir/t.pgz"
# (looked up here: the program's name may be relative to this directory)
chrout=$(address .f256:chrout)
exit_at=$(address .p8_sys_startup:cleanup_at_exit)
(cd "$dir" && SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy F256_OUT="$dir/out.txt" F256_PGZ="$dir/t.pgz" F256_CHROUT=$chrout \
    F256_EXIT=$exit_at timeout "${F256_TIMEOUT:-120}" \
    "$F256_MAME" f256k -rompath "$F256_ROMS" -cfg_directory "$dir/cfg" -nvram_directory "$dir/nvram" \
    -harddisk "$dir/sd.img" -nothrottle -video none -sound none -skip_gameinfo ${F256_WAV:+-wavwrite sound.wav} \
    -autoboot_script "$here/f256run.lua" < /dev/null > mame.log 2>&1)
status=$?
[ -n "$F256_SNAP" ] && cp "$(ls "$dir"/snap/*/*.png 2> /dev/null | head -1)" "$F256_SNAP" 2> /dev/null
[ -n "$F256_WAV" ] && cp "$dir/sound.wav" "$F256_WAV" 2> /dev/null
[ -f "$dir/out.txt" ] && cat "$dir/out.txt"
if [ -f "$dir/out.txt" ] && tail -1 "$dir/out.txt" | grep -q '^(not ended)$'; then status=124; fi
exit $status
