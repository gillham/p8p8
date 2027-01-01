#!/bin/sh
# The Slate target, against the host: each program is built for the host (llvm64) and
# for Slate (-target slate: a NAME.app for the operating system of that name on the
# Commander X16 with a 65816), the first run as it is and the second started from a
# card in Slate's terminal in x16emu (tools/slaterun.py: one emulator run for a batch
# of programs), and what they print is compared.  The 65816 code is what the X16 and
# the SNES suites try; this one is about the target: the header, the start and the end,
# the output, the library on it, and the direct page, which is not page 0 here.
#
# Every program's listing is also looked through for an instruction that reaches page 0
# by an absolute address (tools/dpcheck.py): that is somebody else's memory on Slate.
#
# Where the 6502 family's answer is not the host's, by the language and not by a fault,
# tests/slate/<name>.out (or tests/rp6502/<name>.out, the same cases) is right too.
# tests/slate/<name>.in is given to the program as its input.
# A program that cannot be built for Slate (one for another machine, one with floats,
# one of more than 8 KB) is counted and is not a failure.
#
# SLATECMP_OPTIONS: more options for p8c when it builds for Slate ("-D p8_slate_runtime=1":
# every program through the runtime library in ROM).
#
# SLATE_SRC and SLATE_EMU say where Slate's checkout and the emulator with its test
# patch are (see tools/slaterun.py).
#
# Usage: tests/slatecmp.sh <p8c> <program.p8>...      (needs clang, 64tass, mtools)
p8c=$1
shift
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "$SLATE_SRC" ] || [ -z "$SLATE_EMU" ]; then
    echo "Slate comparison: SLATE_SRC and SLATE_EMU must name Slate's checkout and the emulator with its test patch"
    exit 1
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_slatecmp.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/host" "$work/slate"
same=0
differ=0
unbuilt=0
skipped=0
wrongpage=0
batch=
input=
count=0
run_batch() {
    [ -z "$batch" ] && return
    files=
    for name in $batch; do files="$files $work/slate/$name.app"; done
    python3 "$here/../tools/slaterun.py" $input -o "$work/slate" $files > "$work/batch.out" 2> "$work/batch.err"
    for name in $batch; do
        f=$(cat "$work/slate/$name.src")
        [ -f "$work/slate/$name.out" ] || : > "$work/slate/$name.out"
        if cmp -s "$work/host/$name.out" "$work/slate/$name.out" ||
                { [ -f "$here/slate/$name.out" ] && cmp -s "$here/slate/$name.out" "$work/slate/$name.out"; } ||
                { [ -f "$here/rp6502/$name.out" ] && cmp -s "$here/rp6502/$name.out" "$work/slate/$name.out"; }; then
            same=$((same + 1))
            echo "ok: $f"
        else
            differ=$((differ + 1))
            echo "DIFFERENT: $f"
            diff "$work/host/$name.out" "$work/slate/$name.out" | head -4
        fi
    done
    batch=
    count=0
}
for f in "$@"; do
    name=$(basename "$f" .p8)
    onhost=yes
    if ! "$p8c" -lib "$lib" -target llvm64 -o "$work/host/$name" "$f" > "$work/host.err" 2>&1; then
        if [ ! -f "${f%.p8}.out" ]; then
            skipped=$((skipped + 1))
            continue
        fi
        onhost=no
    fi
    rm -f "$work/slate/$name.app"
    if ! (cd "$work/slate" && "$OLDPWD/$p8c" -lib "$OLDPWD/$lib" -target slate $SLATECMP_OPTIONS -asmlist -out . "$OLDPWD/$f") > "$work/slate.err" 2>&1 || [ ! -f "$work/slate/$name.app" ]; then
        unbuilt=$((unbuilt + 1))
        [ -n "$SLATECMP_VERBOSE" ] && echo "not built: $f: $(grep -v warning "$work/slate.err" | head -1 | cut -c1-110)"
        continue
    fi
    if ! python3 "$here/../tools/dpcheck.py" "$work/slate/$name.list" > "$work/dp.out"; then
        wrongpage=$((wrongpage + 1))
        echo "PAGE 0: $f"
        sed "s|$work/slate/||" "$work/dp.out" | head -6
    fi
    if [ $onhost = yes ]; then
        (cd "$work/host" && timeout 10 "./$name" < /dev/null > "$name.out" 2>&1) 2> /dev/null
        if [ $? -ge 124 ]; then
            skipped=$((skipped + 1))    # (it does not end on the host)
            continue
        fi
    else
        cp "${f%.p8}.out" "$work/host/$name.out"
    fi
    echo "$f" > "$work/slate/$name.src"
    if [ -f "${f%.p8}.in" ]; then
        # (a program that reads its input: by itself, with the file beside it)
        alone=$name         # (run_batch goes through names of its own)
        run_batch
        batch=$alone
        input="-i ${f%.p8}.in"
        run_batch
        input=
        continue
    fi
    batch="$batch $name"
    batch=${batch# }
    count=$((count + 1))
    [ $count -ge ${SLATECMP_BATCH:-16} ] && run_batch
done
run_batch
echo "Slate comparison (x16emu, against the host): $same the same, $differ different, $wrongpage that reach page 0, $unbuilt not built, $skipped not for the host"
[ $differ -eq 0 ] && [ $wrongpage -eq 0 ]
