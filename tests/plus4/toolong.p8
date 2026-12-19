; Plus/4: a program that reaches past $8000, where the ROMs are read: refused.
%import textio

main {
    sub start() {
        uword first = memory("first", 28000, 0)
        uword second = memory("second", 20000, 0)
        txt.print_uw(first + second)
    }
}
