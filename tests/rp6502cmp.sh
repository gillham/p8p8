#!/bin/sh
# The Picocomputer 6502 target, against the host: each program is built for the host
# (llvm64) and for the rp6502 target, the first run as it is and the second in the
# machine's emulator without a window (rp6502-emu --headless: the program's console is
# the emulator's stdin and stdout, and its exit code the emulator's), and what they
# print and the codes they end with are compared.  The 65C02 code is the X16's, which its own suites try; this one
# is about the target: its start, its end, the console, and the library on it.
#
# Where the 6502's answer is not the host's, by the language and not by a fault,
# tests/rp6502/<name>.out is right too: a subroutine's variables are not on a stack
# (ownlocals), a word array is two arrays of bytes (assign), which variables are in the
# zero page (vartags).
#
# A program that cannot be built for the machine (one for another machine's memory or
# its ROM, one with floats, which this target does not have yet) is counted and is not
# a failure.
#
# RP6502_EMU names the emulator (default: rp6502-emu in the path, or the one of the
# macOS application in ~/Applications).
#
# Usage: tests/rp6502cmp.sh <p8c> <program.p8>...      (needs clang and rp6502-emu)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
emu=${RP6502_EMU:-rp6502-emu}
if ! command -v "$emu" > /dev/null 2>&1; then
    emu="$HOME/Applications/rp6502-emu.app/Contents/MacOS/rp6502-emu"
fi
if ! command -v "$emu" > /dev/null 2>&1 && [ ! -x "$emu" ]; then
    echo "rp6502 comparison: no rp6502-emu (RP6502_EMU names it)"
    exit 1
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_rp6502.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/host" "$work/rp"
same=0
differ=0
unbuilt=0
skipped=0
for f in "$@"; do
    name=$(basename "$f" .p8)
    onhost=yes
    if ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        # (a program for this machine alone: what it must print is beside it)
        if [ ! -f "${f%.p8}.out" ]; then
            skipped=$((skipped + 1))
            continue
        fi
        onhost=no
    fi
    rm -f "$work/rp/$name.rp6502"
    # (more options for p8c, for this program: tests/rp6502/<name>.options)
    options=
    [ -f "${f%.p8}.options" ] && options=$(cat "${f%.p8}.options")
    if ! "$p8c" -lib "$lib" -target rp6502 $options -out "$work/rp" "$f" > "$work/rp.err" 2>&1 || [ ! -f "$work/rp/$name.rp6502" ]; then
        unbuilt=$((unbuilt + 1))
        [ -n "$RP6502CMP_VERBOSE" ] && echo "not built: $f: $(grep -v warning "$work/rp.err" | head -1 | cut -c1-110)"
        continue
    fi
    hostcode=0
    if [ $onhost = yes ]; then
        (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.out" 2>&1) 2> /dev/null
        hostcode=$?
    else
        cp "${f%.p8}.out" "$work/host/$name.out"
    fi
    if [ $hostcode -ge 124 ]; then
        skipped=$((skipped + 1))    # (it does not end on the host)
        continue
    fi
    # (the console puts no carriage returns into what the program wrote)
    # (a line ends with a carriage return and a line feed on the machine's console)
    (cd "$work/rp" && timeout 60 "$emu" --headless --phi2 0 --memfill 0 --mute "$name.rp6502" < /dev/null > "$name.raw" 2> "$name.err")
    code=$?
    tr -d '\r' < "$work/rp/$name.raw" > "$work/rp/$name.out"
    if [ $code -ne $hostcode ]; then
        differ=$((differ + 1))
        echo "DIFFERENT: $f: it ends with $code, on the host with $hostcode"
    elif cmp -s "$work/host/$name.out" "$work/rp/$name.out" ||
            { [ -f "$here/rp6502/$name.out" ] && cmp -s "$here/rp6502/$name.out" "$work/rp/$name.out"; }; then
        same=$((same + 1))
        echo "ok: $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f"
        diff "$work/host/$name.out" "$work/rp/$name.out" | head -4
    fi
done
# The video: each program of tests/rp6502/gfx draws and then waits; the emulator
# renders 60 frames and prints the canvas's CRC-32, which must be the one beside the
# program (<name>.crc: written when the picture was looked at and found right).
pictures=0
for f in "$here"/rp6502/gfx/*.p8; do
    [ -f "$f" ] || continue
    name=$(basename "$f" .p8)
    rm -f "$work/rp/$name.rp6502"
    if ! "$p8c" -lib "$lib" -target rp6502 -out "$work/rp" "$f" > "$work/rp.err" 2>&1 || [ ! -f "$work/rp/$name.rp6502" ]; then
        differ=$((differ + 1))
        echo "DIFFERENT: $f: not built: $(grep -v warning "$work/rp.err" | head -1 | cut -c1-110)"
        continue
    fi
    crc=$(cd "$work/rp" && timeout 60 "$emu" --crc --frames 60 --memfill 0 --mute "$name.rp6502" < /dev/null 2> /dev/null | tr -d '\r' | tail -1)
    if [ "$crc" = "$(cat "${f%.p8}.crc" 2> /dev/null)" ]; then
        pictures=$((pictures + 1))
        echo "ok: $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f: the picture's check sum is $crc"
    fi
done
# Programs that are worked by a script of the emulator (tests/rp6502/input: keys,
# gamepads, a mouse, a tablet; tests/rp6502/sound): the script presses and waits for
# what the program prints, and the emulator ends with 0 when every line of it held.
scripted=0
for f in "$here"/rp6502/input/*.p8 "$here"/rp6502/sound/*.p8; do
    [ -f "$f" ] || continue
    name=$(basename "$f" .p8)
    rm -f "$work/rp/$name.rp6502"
    if ! "$p8c" -lib "$lib" -target rp6502 -out "$work/rp" "$f" > "$work/rp.err" 2>&1 || [ ! -f "$work/rp/$name.rp6502" ]; then
        differ=$((differ + 1))
        echo "DIFFERENT: $f: not built: $(grep -v warning "$work/rp.err" | head -1 | cut -c1-110)"
        continue
    fi
    if (cd "$work/rp" && timeout 120 "$emu" --script "${f%.p8}.script" --memfill 0 --mute "$name.rp6502" > "$name.log" 2>&1 < /dev/null); then
        scripted=$((scripted + 1))
        echo "ok: $f"
    else
        differ=$((differ + 1))
        echo "DIFFERENT: $f: $(grep 'rp6502-emu: ' "$work/rp/$name.log" | head -1 | sed "s|$here/||" | cut -c1-150)"
    fi
done
echo "rp6502 comparison (rp6502-emu, against the host): $same the same, $differ different, $unbuilt not built, $skipped not for the host; $pictures pictures and $scripted scripted programs as expected"
[ "$differ" -eq 0 ]
