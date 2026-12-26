#!/bin/sh
# make f256flatcmp: the f256flat target against the host, on a real machine (there is no
# emulator of an F256 with a 65816).  Each program is built for the host (llvm64) and for
# f256flat; the second is sent to the machine with p8f256run, and the text screen it
# leaves is compared with what the host's printed.  The screen is all there is to read:
# empty lines and spaces at the ends of lines do not count, and of a program that prints
# more than 50 lines, or a line longer than the screen's 80 columns, only the last 30
# lines that fit are compared.  As in tests/f256cmp.sh, tests/f256/<name>.out is right
# too where the 6502's answer is not the host's by the language.
#
#   tests/f256flatcmp.sh <p8c> <program.p8>...
#
# p8f256run's own settings apply (F256_MGR, FOENIXMGR, F256_PAUSE); F256_SECONDS (8) is
# how long a program gets.
p8c=$1
shift
here=$(cd "$(dirname "$0")" && pwd)
lib=${P8P8_LIB:-$here/../lib}
runner=${F256_RUN:-$here/../tools/f256hw.py}
work=$(mktemp -d "${TMPDIR:-/tmp}/p8f256flatcmp.XXXXXX")
mkdir -p "$work/host" "$work/flat"
same=0; differ=0; unbuilt=0; skipped=0
tidy() {
    tr -d '\r' < "$1" | sed 's/ *$//' | grep -v '^$' > "$2"
}
for f in "$@"; do
    name=$(basename "$f" .p8)
    if ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        skipped=$((skipped + 1)); continue
    fi
    (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.raw" 2>&1)
    if [ $? -ge 124 ]; then skipped=$((skipped + 1)); continue; fi
    rm -f "$work/flat/$name.pgz"
    if ! "$p8c" -lib "$lib" -target f256flat -out "$work/flat" "$f" > "$work/flat.err" 2>&1 || [ ! -f "$work/flat/$name.pgz" ]; then
        unbuilt=$((unbuilt + 1))
        [ -n "$F256CMP_VERBOSE" ] && echo "not built: $f: $(grep -v warning "$work/flat.err" | head -1 | cut -c1-110)"
        continue
    fi
    python3 "$runner" --seconds "${F256_SECONDS:-8}" "$work/flat/$name.pgz" > "$work/flat/$name.raw" 2>&1
    tidy "$work/flat/$name.raw" "$work/flat/$name.out"
    ok=0
    for expected in "$work/host/$name.raw" "$here/f256/$name.out"; do
        [ -f "$expected" ] || continue
        tidy "$expected" "$work/expected"
        if [ "$(wc -l < "$work/expected")" -gt 50 ] || awk 'length($0) > 80 { long = 1 } END { exit !long }' "$work/expected"; then
            awk 'length($0) <= 80' "$work/expected" | tail -30 > "$work/e.tail"
            # (the same lines of the screen: those that the expected text's last 30 are)
            tail -"$(wc -l < "$work/e.tail" | tr -d ' ')" "$work/flat/$name.out" > "$work/s.tail"
            awk 'length($0) > 80 { long = 1 } END { exit !long }' "$work/expected" && { grep -F -x -f "$work/e.tail" "$work/flat/$name.out" > "$work/s.tail"; grep -F -x -f "$work/flat/$name.out" "$work/e.tail" > "$work/e2.tail"; mv "$work/e2.tail" "$work/e.tail"; }
            cmp -s "$work/e.tail" "$work/s.tail" && ok=1
        else
            cmp -s "$work/expected" "$work/flat/$name.out" && ok=1
        fi
        [ $ok = 1 ] && break
    done
    if [ $ok = 1 ]; then
        same=$((same + 1)); echo "ok: $f"
    else
        differ=$((differ + 1)); echo "DIFFERENT: $f"
        tidy "$work/host/$name.raw" "$work/expected"
        diff "$work/expected" "$work/flat/$name.out" | head -6
    fi
done
echo "f256flat comparison (on the machine, against the host): $same the same, $differ different, $unbuilt not built, $skipped not for the host"
[ "$differ" -eq 0 ]
