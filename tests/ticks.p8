; sys.ticks() on the host: a clock of 60ths of a second.  Half a second of sys.wait() is
; about 30 of them.
%import textio

main {
    sub start() {
        uword before = sys.ticks()
        sys.wait(30)
        uword passed = sys.ticks() - before
        if passed >= 25 and passed <= 60
            txt.print("ticks: about 30 in half a second\n")
        else {
            txt.print("ticks: ")
            txt.print_uw(passed)
            txt.print(" in half a second\n")
        }
    }
}
