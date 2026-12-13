#!/bin/sh
# -depfile: the rule for make that p8c writes after a build.  tests/depfile is copied
# and built by a Makefile that includes the rule; then make is run again after nothing
# was changed, after each kind of file was touched, and after a module was taken out
# of the program and deleted.  The library's files are counted, not listed (which
# ones a program imports is the library's business); the overlay program is there for
# a file that only the assembler reads.
# The Makefile compares with tests/expected/depfile.txt.
#
# Usage: tests/depfile.sh <p8c>         (needs 64tass and make in the path)
p8c=${1:-build/llvm64/p8c}
lib=${P8P8_LIB:-lib}
case $p8c in /*) ;; *) p8c=$PWD/$p8c ;; esac
case $lib in /*) ;; *) lib=$PWD/$lib ;; esac
work=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_dep.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp -R tests/depfile/. "$work/"
cp tests/overlay/overlays.p8 "$work/"
cd "$work" || exit 1
mkdir build
cat > Makefile <<MAKE
build/main.prg:
	@"$p8c" -lib "$lib" -target c64 -srcdirs "more parts" -o build/main.prg -depfile build/main.d main.p8 && echo "built"
-include build/main.d
MAKE
again() {
    /bin/sleep 1
    [ -n "$1" ] && touch "$1"
    make 2>&1 | sed "s|$work|WORK|g" | grep -v "is up to date" || true
}
echo "-- the first build, and the rule"
make 2>&1
sed "s|$lib|LIB|g" build/main.d | grep -v '^ *LIB\|^LIB'
[ "$(grep -c "^ *$lib/" build/main.d)" -gt 5 ] && echo "and more than five files of the library"
echo "the target's file: $(grep -c "^$lib/targets/c64/target.properties:\$" build/main.d)"
echo "-- nothing changed"
again ""
echo "-- the main module touched"
again main.p8
echo "-- a module touched"
again part.p8
echo "-- the module in a directory with a space touched"
again "more parts/other.p8"
echo "-- the included assembly touched"
again extra.asm
echo "-- the included binary touched"
again table.bin
echo "-- a file that nothing imports touched"
again unused.p8
echo "-- a module taken out of the program and deleted"
grep -v 'part' main.p8 > main.new && mv main.new main.p8 && rm part.p8
again ""
grep -c 'part.p8' build/main.d
echo "-- a program with overlays: the file that the assembler reads, and one target"
"$p8c" -lib "$lib" -target c64 -o build/ov.prg -depfile build/ov.d overlays.p8 || exit 1
sed "s|$lib|LIB|g" build/ov.d | grep 'overlay_reu\|^build'
ls build | grep 'tmp$'
echo "-- without a build"
"$p8c" -lib "$lib" -target c64 -srcdirs "more parts" -check -depfile build/no.d main.p8 2>&1 | grep -v "^building\|^ *$"
ls build | grep '^no'
exit 0
