#!/bin/sh
# The SDL window's text screen: tests/sdl/screen.p8 is built for the host with the
# library's targets/sdl and run with SDL's dummy video driver, which needs no display;
# the checksum of the picture it saves is printed; tests/sdl/pads.p8 the same way, for
# sdl_input.
# Then the font: the module the
# library imports must be what tools/sdlfont.py makes of the font file.
# The Makefile compares with tests/expected/sdltext.txt.
#
# Usage: tests/sdltext.sh <p8c>       (needs SDL2: sdl2-config says where it is)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if ! command -v sdl2-config > /dev/null 2>&1; then
    echo "tests/sdltext.sh: no sdl2-config: SDL2 is not installed" >&2
    exit 1
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_sdltext.XXXXXX")
trap 'rm -rf "$work"' EXIT
links=
for word in $(sdl2-config --libs); do
    case $word in -L*) links="$links -Xlink $word" ;; esac
done
# shellcheck disable=SC2086
"$p8c" -lib "$lib" -srcdirs "$lib/targets/sdl" -target llvm64 $links -o "$work/screen" "$here/sdl/screen.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy ./screen)
echo "screen: exit status $?"
echo "picture: $(cksum < "$work/screen.bmp" | tr -s ' ')"
[ -n "$SDLTEXT_KEEP" ] && cp "$work/screen.bmp" "$SDLTEXT_KEEP"
# pads: every routine of sdl_input, whatever controllers there are
"$p8c" -lib "$lib" -srcdirs "$lib/targets/sdl" -target llvm64 $links -o "$work/pads" "$here/sdl/pads.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
(cd "$work" && SDL_VIDEODRIVER=dummy ./pads)
echo "pads: exit status $?"
echo "picture: $(cksum < "$work/pads.bmp" | tr -s ' ')"
python3 "$here/../tools/sdlfont.py" check "$lib/targets/sdl/font8x8.txt" "$lib/targets/sdl/sdl_font.p8" && echo "font: the module is the font file's"
