#!/bin/sh
# The host library (the library's targets/host).  tests/hostsdk/screen.p8 (the text
# screen), pads.p8 (host_input) and tiles.p8 (host_tiles) are built with -target host and
# run with SDL's dummy video driver, which needs no display; the checksum of the picture
# each saves is printed.  Then host_save and host_audio, which print, and the font: the
# module the library imports must be what tools/hostfont.py makes of the font file.
# The Makefile compares with tests/expected/hostsdk.txt.
#
# Usage: tests/hostsdk.sh <p8c>       (needs SDL2: sdl2-config says where it is)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if ! command -v sdl2-config > /dev/null 2>&1; then
    echo "tests/hostsdk.sh: no sdl2-config: SDL2 is not installed" >&2
    exit 1
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_hostsdk.XXXXXX")
trap 'rm -rf "$work"' EXIT
links=
for word in $(sdl2-config --libs); do
    case $word in -L*) links="$links -Xlink $word" ;; esac
done
"$p8c" -lib "$lib" -target host -o "$work/screen" "$here/hostsdk/screen.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy ./screen)
echo "screen: exit status $?"
echo "picture: $(cksum < "$work/screen.bmp" | tr -s ' ')"
[ -n "$HOSTSDK_KEEP" ] && cp "$work/screen.bmp" "$HOSTSDK_KEEP"
# pads: every routine of host_input, whatever controllers there are
"$p8c" -lib "$lib" -target host -o "$work/pads" "$here/hostsdk/pads.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy ./pads)
echo "pads: exit status $?"
echo "picture: $(cksum < "$work/pads.bmp" | tr -s ' ')"
# tiles: two layers, both kinds of tile, colours, the font, a palette entry changed afterwards
"$p8c" -lib "$lib" -target host -o "$work/tiles" "$here/hostsdk/tiles.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy ./tiles)
echo "tiles: exit status $?"
echo "picture: $(cksum < "$work/tiles.bmp" | tr -s ' ')"
# saved data and sound print to the terminal: built with those two modules alone before the
# library's, so that textio is the terminal's.  The slots are files in the work directory,
# and the samples are made without the machine's sound.
mkdir "$work/only"
cp "$lib/targets/host/host_save.p8" "$lib/targets/host/host_audio.p8" "$lib/targets/host/host_audio.c" "$work/only/"
for name in save sound; do
    # shellcheck disable=SC2086
    "$p8c" -lib "$lib" -srcdirs "$work/only" -target llvm64 $links -o "$work/$name" "$here/hostsdk/$name.p8" > "$work/err" 2>&1 \
        || { cat "$work/err"; exit 1; }
    (cd "$work" && ./$name)
    echo "$name: exit status $?"
done
# the sound itself, with SDL's dummy driver: it opens, plays and closes
(cd "$work" && SDL_AUDIODRIVER=dummy ./sound play)
echo "sound played: exit status $?"
python3 "$here/../tools/hostfont.py" check "$lib/targets/host/font8x8.txt" "$lib/targets/host/host_font.p8" && echo "font: the module is the font file's"
