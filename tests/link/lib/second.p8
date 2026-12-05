; %link with a path, and the first library named again: each is linked once.
%link "libclink.a", "libsecond.a"

second {
    extsub second_square(long value) -> long
}
