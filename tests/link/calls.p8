; Calls of C routines from libraries that the modules' %link directives name.
%import textio
%import clink
%link "m"

main {
    extsub cbrt(float value) -> float

    sub start() {
        txt.print_l(clink.clink_triple(14))
        txt.nl()
        txt.print_l(clink.clink_sum(100000, 23456) as long)
        txt.nl()
        txt.print_l(second.second_square(12))
        txt.nl()
        txt.print_l(cbrt(27.0) as long)
        txt.nl()
    }
}
