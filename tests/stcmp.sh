#!/bin/sh
# The Atari ST target: each program is built for the host (llvm64) and for atarist,
# the first run as it is and the second in Hatari (tests/strun.sh), and what they
# print is compared.  The ST's lines end with a carriage return and a line feed, and
# the system may print empty lines before the program starts: neither counts.
#
# Where the two differ and P8P8_VAMOS names vamos, the program is built for the
# Amiga 500 too (the same processor and code generator, another system) and run
# there: a line that depends on the byte order is the same on those two, and every
# line must be the host's or the Amiga's.  Only for the programs that
# tests/atarist/byteorder.txt names: the same code generator writes both programs,
# so a fault of its own would pass this way.
#
# A program that reads or writes a word or a long at an odd address is stopped by a
# 68000 (an address error; a struct's fields are packed, and keeping them even is
# the program's own business, as upstream's manual says).  Hatari's trace shows it,
# and such a program is counted apart: vamos and the later processors let it pass.
#
# A program with floats prints six digits after the point here and up to 17 on the
# host: there tests/floatsame.py compares, number by number, to seven digits.
# A program that cannot be built is counted apart.
# Where tests/atarist/<name>.out exists, that is what the program must print
# (tests/macplus/<name>.out first for the Macintosh).
#
# Usage: tests/stcmp.sh <p8c> <program.p8>...
#        (needs clang, vasmm68k_mot and hatari; see tests/strun.sh for the variables)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_stcmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/host" "$work/st" "$work/amiga"
# (STCMP_TARGET=macplus: the same comparison for the Macintosh Plus, run in MAME by
# tests/macrun.sh, which says what it needs.)
# (STCMP_TARGET=amiga500: the same comparison for the Amiga 500, run in vamos, which
# P8P8_VAMOS names: for the programs with floats, which upstream's compiler builds for
# an FPU there)
# (STCMP_TARGET=genesis: the same comparison for the Sega Genesis, a cartridge run in
# MAME by tests/genesisrun.sh; tests/genesis/<name>.out is what a program must print,
# and tests/genesis/<name>.pad the buttons that are held while it runs.)
machine=${STCMP_TARGET:-atarist}
clean() {
    tr -d '\r' | awk 'started || $0 != "" { started = 1; print }'
}
tosname="Hatari, EmuTOS"
[ -n "$ST_TOS" ] && tosname="Hatari, $(basename "$ST_TOS")"
agree() {
    # agree <a> <b> <c>: has c as many lines as a and b, and is every line of it that of a or of b?
    [ "$(wc -l < "$1")" -eq "$(wc -l < "$3")" ] && [ "$(wc -l < "$2")" -eq "$(wc -l < "$3")" ] &&
        paste -d '\001' "$1" "$2" "$3" | awk -F '\001' '$3 != $1 && $3 != $2 { bad = 1 } END { exit bad }'
}
odd=0; same=0; differ=0; unbuilt=0; skipped=0; order=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    signal=0
    if [ "$machine" = macplus ] && [ -f "$here/macplus/$name.out" ]; then
        clean < "$here/macplus/$name.out" > "$work/host/$name.out"
    elif [ "$machine" = genesis ] && [ -f "$here/genesis/$name.out" ]; then
        clean < "$here/genesis/$name.out" > "$work/host/$name.out"
    elif [ -f "$here/atarist/$name.out" ]; then
        clean < "$here/atarist/$name.out" > "$work/host/$name.out"
    elif ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        skipped=$((skipped + 1))
        continue
    else
        (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.raw" 2>&1) 2> /dev/null
        case $? in 13[0-9]) signal=1 ;; esac
        clean < "$work/host/$name.raw" > "$work/host/$name.out"
    fi
    built=$work/st/$name.tos
    [ "$machine" = atarist ] || built=$work/st/$name
    [ "$machine" = macplus ] && built=$work/st/$name.bin
    [ "$machine" = genesis ] && built=$work/st/$name.gen
    if ! "$p8c" -lib "$lib" -target "$machine" -out "$work/st" "$f" > "$work/st.err" 2>&1 || [ ! -f "$built" ]; then
        unbuilt=$((unbuilt + 1))
        echo "not built: $f: $(grep -v warning "$work/st.err" | head -1 | cut -c1-110)"
        continue
    fi
    : > "$work/trace"
    if [ "$machine" = atarist ]; then
        ST_TRACE="$work/trace" "$here/strun.sh" "$built" 2> /dev/null | clean > "$work/st/$name.out"
    elif [ "$machine" = macplus ]; then
        MAC_TRACE="$work/trace" "$here/macrun.sh" "$built" 2> /dev/null | clean > "$work/st/$name.out"
    elif [ "$machine" = genesis ]; then
        pad=
        [ -f "$here/genesis/$name.pad" ] && pad=$(cat "$here/genesis/$name.pad")
        GENESIS_PAD=$pad GENESIS_SCREEN= "$here/genesisrun.sh" "$built" > "$work/st/$name.raw" 2> /dev/null
        # (the library ends a program that the processor stopped with a code of its own)
        case $? in
            253) echo "system error 2" > "$work/trace" ;;
            252) echo "system error 1" > "$work/trace" ;;
        esac
        clean < "$work/st/$name.raw" > "$work/st/$name.out"
    else
        (cd "$work/st" && timeout 20 "${P8P8_VAMOS:-vamos}" -C 68000 "$name" < /dev/null 2> /dev/null | clean > "$name.out"; exit 0)
    fi
    if cmp -s "$work/host/$name.out" "$work/st/$name.out" ||
            { grep -q '^%import floats' "$f" && python3 "$here/floatsame.py" "$work/host/$name.out" "$work/st/$name.out" 6; }; then
        same=$((same + 1))
        echo "ok: $f"
    elif grep -q 'cpu exception 3 \|^system error 2$' "$work/trace"; then
        odd=$((odd + 1))
        echo "not for a 68000 (a word or a long at an odd address, which stops it): $f"
    elif grep -q 'cpu exception 2 currpc [0-9a-f]\{1,5\} \|^system error 1$' "$work/trace"; then
        # (a bus error at an address of the program's, not of the ROM's: it reads or
        #  writes memory that is the system's, as a program for a machine's addresses does)
        odd=$((odd + 1))
        echo "not for this machine (it reads or writes memory that is not its own): $f"
    elif [ "$machine" != amiga500 ] && [ -n "$P8P8_VAMOS" ] && grep -qx "$f" "$here/atarist/byteorder.txt" && "$p8c" -lib "$lib" -target amiga500 -out "$work/amiga" "$f" > /dev/null 2>&1 &&
            (cd "$work/amiga" && timeout 20 "$P8P8_VAMOS" -C 68000 "$name" < /dev/null 2> /dev/null | clean > "$name.out"; exit 0) &&
            agree "$work/host/$name.out" "$work/amiga/$name.out" "$work/st/$name.out"; then
        same=$((same + 1))
        order=$((order + 1))
        echo "ok (lines as the Amiga 500's program prints them, where the host's differ): $f"
    elif [ $signal = 1 ]; then
        # (the host's program was ended by a signal before it printed all of this: one
        #  that keeps an address in a word, which is right where an address is 16 bits)
        skipped=$((skipped + 1))
        echo "not for the host (a signal ends it there, before it has printed all of this): $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        diff "$work/host/$name.out" "$work/st/$name.out" | head -4
    fi
done
[ "$machine" = atarist ] || tosname="target $machine in vamos"
[ "$machine" = macplus ] && tosname="a Macintosh Plus in MAME"
[ "$machine" = genesis ] && tosname="a Sega Genesis in MAME"
echo "68000 comparison ($machine: $tosname, against the host): $same the same ($order of them as on the Amiga 500), $differ different, $unbuilt not built, $odd not for a 68000, $skipped not for the host"
[ "$differ" -eq 0 ]
