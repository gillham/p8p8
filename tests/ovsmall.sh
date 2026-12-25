#!/bin/sh
# -ovsmall (the smaller ways into the overlays): the programs of tests/overlaycheck.sh
# built with it must print what they print without it.  Runs that script with a p8c
# that adds the option; the Makefile compares with the same tests/expected/overlaycheck.txt.
#
# Usage: tests/ovsmall.sh <p8c>         (needs what tests/overlaycheck.sh needs)
p8c=${1:-build/llvm64/p8c}
case $p8c in /*) ;; *) p8c=$(pwd)/$p8c ;; esac
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/p8p8_ovsmall.XXXXXX")
trap 'rm -rf "$dir"' EXIT
printf '#!/bin/sh\nexec "%s" -ovsmall "$@"\n' "$p8c" > "$dir/p8c"
chmod +x "$dir/p8c"
"$here/overlaycheck.sh" "$dir/p8c"
