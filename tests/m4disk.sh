#!/bin/sh
# Runs a TRS-80 Model 4 program from a disk in the emulator trs80gp and prints what it
# printed: for a program that needs files beside it (its overlays).  Every file given is
# brought onto a blank disk in drive 2 by the emulator's own IMPORT2 (its utilities disk
# in drive 1, the files' directory as its FreHD), under its name in capitals with the
# DOS's "/" for the dot; then the first one's name is typed.  The program must be built
# with tests/z80/trs80gp-m4.properties: its output goes to the printer too, which
# trs80gp -batch writes to a file, and it ends the emulator itself.  TRS80GP names the
# emulator when it is not in the path.  A window opens for each run.
#
# Usage: tests/m4disk.sh <program.cmd> [<file>...]   (the exit status is 124 when it did not end;
#        M4DISK_SCREEN=1 prints the screen's text instead, for a program that ends at the DOS;
#        M4DISK_AGAIN=1 runs the program twice;
#        M4DISK_OPTIONS: more options for the emulator, as "-mem 64" for a machine of 64 KB)
dir=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_m4disk.XXXXXX")
trap 'rm -rf "$dir"' EXIT
first=
count=$#
for f in "$@"; do
    base=$(basename "$f")
    lower=$(echo "$base" | tr 'A-Z' 'a-z')
    cp "$f" "$dir/$lower" || exit 2
    name=$(echo "$lower" | tr 'a-z.' 'A-Z/')
    [ -z "$first" ] && first=${name%%/*}
    # (the emulator's options take the place of the files, one after the other)
    set -- "$@" -i "IMPORT2 $lower $name:2\\r" -id "${M4DISK_IMPORT:-400}"
done
shift "$count"
if [ -n "$M4DISK_AGAIN" ]; then
    # (the program twice: what it left behind must not stop the second run)
    set -- "$@" -i "$first\\r" -id "${M4DISK_FRAMES:-900}"
fi
if [ -n "$M4DISK_SCREEN" ]; then
    set -- "$@" -i "$first\\r" -id "${M4DISK_FRAMES:-900}" -it -ix
else
    set -- "$@" -i "$first\\r" -id "${M4DISK_FRAMES:-6000}" -ix
fi
# (the options are timed; the program itself ends the emulator before the last delay is over)
(cd "$dir" && timeout "${TRS80_TIMEOUT:-120}" "${TRS80GP:-trs80gp}" -ee -batch -turbo -im wp 0 off -m4 \
    -frehd -frehd_dir "$dir" $M4DISK_OPTIONS -d1 :tu4 -d2 :tb4 -id 900 "$@" < /dev/null > /dev/null 2>&1)
status=$?
if [ -n "$M4DISK_SCREEN" ]; then
    [ -f "$dir/trs80-text-0.bin" ] && LC_ALL=C tr -c '\040-\176' ' ' < "$dir/trs80-text-0.bin" | fold -w 80 | sed 's/ *$//' | grep -v '^$'
else
    [ -f "$dir/trs80-printer.txt" ] && cat "$dir/trs80-printer.txt"
fi
exit $status
