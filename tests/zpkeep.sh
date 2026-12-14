#!/bin/sh
# The zero page locations of a target's zp_restore list (what JiffyDOS keeps between its
# commands, lib/docs/jiffydos.md): a basicsafe program that gets them for its variables
# must put back what was in them, at its end and at sys.exit().  Each program is run in
# VICE with known bytes in those locations, and they are read again when BASIC is back.
#
# Usage: tests/zpkeep.sh <p8c>         (needs 64tass, x64sc and xvic in the path)
p8c="$1"
work="${TMPDIR:-/tmp}/p8p8_zpkeep.$$"
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT

# machine, emulator and its options, BASIC's "ready" address, the locations
one() {
    target="$1"; ready="$2"; cells="$3"; shift 3
    for program in keep exit; do
        dir="$work/$target-$program"
        mkdir -p "$dir"
        "$p8c" -target "$target" -quiet -out "$dir" tests/zpkeep/$program.p8 > "$dir/build.txt" 2>&1 || { cat "$dir/build.txt"; continue; }
        entry=$(awk '$3 == ".prog8_entrypoint" { print $2 }' "$dir/$program.vice-mon-list" | sed 's/^C://')
        saved=$(grep -c 'sta  p8_zp_saved' "$dir/$program.asm")
        # the bytes go in when the program starts; the page is written out whenever BASIC
        # says ready, the last time after the program
        {
            n=1
            for c in $cells; do
                printf 'trace exec %s\ncommand %s "fill %s %s a%s"\n' "$entry" "$n" "$c" "$c" "$n"
                n=$((n + 1))
            done
            printf 'trace exec %s\ncommand %s "bsave \\"zp.bin\\" 0 0000 00ff"\n' "$ready" "$n"
        } > "$dir/mon.txt"
        (cd "$dir" && exec "$@" -console -warp -limitcycles 40000000 -moncommands mon.txt \
            -autostart $program.prg > emu.txt 2>&1 < /dev/null)
        printf '%s %s: %s locations saved;' "$target" "$program" "$saved"
        if [ -f "$dir/zp.bin" ]; then
            for c in $cells; do
                printf ' $%s=%s' "$c" "$(od -An -tx1 -j $((0x$c)) -N 1 "$dir/zp.bin" | tr -d ' ')"
            done
            printf '\n'
        else
            printf ' (BASIC did not come back)\n'
        fi
    done
}

one c64 a474 "b0 b1 be bf" x64sc
one vic20 c474 "9b b0 b1 be" xvic -memory none
one vic20plus8 c474 "9b b0 b1 be" xvic -memory 8k
