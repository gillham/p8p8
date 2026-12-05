/* The C side of tests/link.sh: a library that the test builds and a module links. */
int clink_triple(int value) { return value * 3; }
long clink_sum(long a, long b) { return a + b; }
