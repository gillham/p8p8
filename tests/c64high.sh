#!/bin/sh
# A C64 program that is long enough to reach beyond $a000: its startup block, which
# switches the BASIC ROM out and in, must be below that address (the target's
# startup_first), and so must the reset at the end of a program that had the zero page.
# Each program is built short and long and run in VICE.  The screen is written out
# whenever BASIC says ready (the last time after the program) and whenever the machine
# is reset; the program's line must be on it.
#
# Usage: tests/c64high.sh <p8c>         (needs 64tass and x64sc in the path)
p8c="$1"
work="${TMPDIR:-/tmp}/p8p8_c64high.$$"
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT

for program in back reset; do
    for fill in 100 38800 39500 41000; do
        dir="$work/$program-$fill"
        mkdir -p "$dir"
        sed "s/FILL/$fill/" tests/c64high/$program.p8 > "$dir/$program.p8"
        "$p8c" -target c64 -quiet -out "$dir" "$dir/$program.p8" > "$dir/build.txt" 2>&1 || { cat "$dir/build.txt"; continue; }
        printf 'trace exec a474\ncommand 1 "bsave \\"ready.bin\\" 0 0400 07e7"\n' > "$dir/mon.txt"
        printf 'trace exec fce2\ncommand 2 "bsave \\"reset.bin\\" 0 0400 07e7"\n' >> "$dir/mon.txt"
        (cd "$dir" && exec x64sc -console -warp -limitcycles 60000000 -moncommands mon.txt \
            -autostartprgmode 1 -autostart $program.prg > emu.txt 2>&1 < /dev/null)
        # "started" in screen codes
        seen() {
            [ -f "$1" ] && od -An -v -tx1 "$1" | tr -d ' \n' | grep -q '13140112140504'
        }
        if [ $program = back ]; then
            result=no; seen "$dir/ready.bin" && result=yes
            printf 'back %s: the line is there and BASIC is back: %s\n' "$fill" "$result"
        else
            result=no; seen "$dir/reset.bin" && ! seen "$dir/ready.bin" && result=yes
            printf 'reset %s: the line was there at the reset, and BASIC is back after it: %s\n' "$fill" "$result"
        fi
    done
done
