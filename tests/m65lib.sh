#!/bin/sh
# The MEGA65's own library modules (tests/m65lib/*.p8): each program is built for the
# mega65 target as 45GS02 code and as 6502 code, run in xmega65 (Xemu) without a
# window, and what it leaves on the text screen is printed (make m65lib compares that
# with tests/expected/m65lib.txt).
#
# Usage: tests/m65lib.sh <p8c> <file.p8>...
# Needs 64tass and xmega65 in the path.  M65LIB_SECONDS: how long a program may run (30).
p8c=$1
shift
lib=${P8P8_LIB:-lib}
seconds=${M65LIB_SECONDS:-30}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_m65lib.XXXXXX")
trap 'rm -rf "$work"' EXIT
for f in "$@"; do
    name=$(basename "$f" .p8)
    for cpu in 45gs02 6502; do
        echo "== $name ($cpu)"
        rm -f "$work/$name.prg" "$work/$name.scr"
        if ! "$p8c" -target mega65 -D "prog8_exit_noreset:=1" -lib "$lib" -cpu "$cpu" -out "$work" "$f" > "$work/err" 2>&1 || [ ! -f "$work/$name.prg" ]; then
            echo "(does not build)"
            grep -v '^$' "$work/err" | head -4 | cut -c1-200
            continue
        fi
        (cd "$work" && timeout "$seconds" xmega65 -headless -sleepless -besure -prg "$name.prg" -prgexit \
            -dumpscreen "$name.scr" > "$name.log" 2>&1 < /dev/null)
        if [ -f "$work/$name.scr" ]; then
            # (from the RUN on when the program left the screen as it was; without the
            # cursor, the READY lines and the blank ones)
            if grep -q '^ RUN:' "$work/$name.scr"; then
                sed -n '/^ RUN:/,$p' "$work/$name.scr" | sed 1d
            else
                cat "$work/$name.scr"
            fi | sed 's/{\$A0}//g' | grep -v '^READY' | grep -v '^ *$'
        else
            echo "(no screen: the program did not come back)"
        fi
    done
done
