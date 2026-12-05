#!/bin/sh
# %link: tests/link/calls.p8 is built for the host with two C libraries that this script
# makes beside the modules that name them (tests/link/lib, copied to a work directory),
# and run; what it prints is printed, then the libraries as the link command has them.
# The Makefile compares with tests/expected/link.txt.
#
# Usage: tests/link.sh <p8c>       (needs clang and ar)
p8c=$1
lib=${P8P8_LIB:-lib}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_link.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp -R "$here/link" "$work/link"
for name in clink second; do
    ${CLANG:-clang} -c -o "$work/$name.o" "$work/link/lib/$name.c" || exit 1
    ar rcs "$work/link/lib/lib$name.a" "$work/$name.o" || exit 1
done
"$p8c" -lib "$lib" -srcdirs "$work/link/lib" -target llvm64 -o "$work/calls" "$work/link/calls.p8" > "$work/err" 2>&1 \
    || { cat "$work/err"; exit 1; }
"$work/calls"
# (each library once, a module's after those of the module that imports it)
"$p8c" -verbose -lib "$lib" -srcdirs "$work/link/lib" -target llvm64 -o "$work/calls" "$work/link/calls.p8" 2>&1 |
    tr ' ' '\n' | grep -e '^"-lm"$' -e 'lib[a-z]*\.a"$' | sed 's|.*/||; s|"||g'
