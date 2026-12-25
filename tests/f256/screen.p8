; txt.width and txt.height follow f256.set_screen_mode.
%import textio

main {
    sub start() {
        ubyte mode
        for mode in 0 to 3 {
            f256.set_screen_mode(mode)
            txt.print_ub(txt.width())
            txt.chrout('x')
            txt.print_ub(txt.height())
            txt.nl()
        }
        f256.set_screen_mode(0)
        txt.print_ub(txt.width())
        txt.chrout('x')
        txt.print_ub(txt.height())
        txt.nl()
    }
}
