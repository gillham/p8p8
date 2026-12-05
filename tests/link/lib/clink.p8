; %link with a file: looked for beside this module (tests/link.sh builds it there).
%import second
%link "libclink.a"

clink {
    extsub clink_triple(long value) -> long
    extsub clink_sum(quad a, quad b) -> quad
}
