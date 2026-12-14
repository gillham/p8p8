#!/bin/sh
# 64tass gives up on a branch ("can't calculate stable value", its --long-branch going
# back and forth): p8c writes that branch out as the long form and runs it again.
# The assembler here is a stand-in that says so for the first conditional branch of
# the assembly it is given, once, and then hands over to the real one; the program
# must come out, three bytes longer.
#
# Usage: tests/unstable.sh <p8c>         (needs 64tass in the path)
p8c="$1"
work="${TMPDIR:-/tmp}/p8p8_unstable.$$"
mkdir -p "$work/bin" "$work/out" "$work/plain"
trap 'rm -rf "$work"' EXIT
real=$(command -v 64tass)
cat > "$work/bin/64tass" <<EOF
#!/bin/sh
for a in "\$@"; do asm="\$a"; done
if [ ! -f "$work/said" ]; then
    : > "$work/said"
    line=\$(grep -n -E '^ +b(ne|eq|cc|cs|pl|mi) +p8_label_gen_' "\$asm" | head -1 | cut -d: -f1)
    echo "\$asm:\$line:5: error: can't calculate stable value" >&2
    echo "64tass: fatal error: too many passes" >&2
    exit 1
fi
exec "$real" "\$@"
EOF
chmod +x "$work/bin/64tass"
"$p8c" -target c64 -quiet -out "$work/plain" tests/programs/loopsub.p8
PATH="$work/bin:$PATH" "$p8c" -target c64 -quiet -out "$work/out" tests/programs/loopsub.p8 2>&1 | sed "s|$work|WORK|g"
echo "the program was built: $([ -f "$work/out/loopsub.prg" ] && echo yes || echo no)"
echo "branches written out long: $(grep -c '\*+5' "$work/out/loopsub.asm")"
echo "bytes more than the plain build: $(( $(wc -c < "$work/out/loopsub.prg") - $(wc -c < "$work/plain/loopsub.prg") ))"
echo "what the assembler said was cleared away: $([ -f "$work/out/loopsub.asm.err" ] && echo no || echo yes)"
# an error of another kind is passed on as it is
cat > "$work/bin/64tass" <<EOF
#!/bin/sh
echo "some.asm:3:1: error: not defined symbol 'x'" >&2
exit 1
EOF
PATH="$work/bin:$PATH" "$p8c" -target c64 -quiet -out "$work/out" tests/programs/loopsub.p8 2>&1 | sed "s|$work|WORK|g" | cut -c1-60
