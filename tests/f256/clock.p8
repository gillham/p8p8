; The clock: sys.wait waits frames of 1/60 s by the kernel's counter, cbm.RDTIM16 counts
; them, sys.waitvsync waits for the next one, and two calls of sys.entropy differ.
%import textio

main {
    sub start() {
        uword t0 = cbm.RDTIM16()
        sys.wait(30)
        uword passed = cbm.RDTIM16() - t0
        txt.print("30 frames: ")
        txt.print_bool(passed >= 30 and passed <= 31)
        txt.nl()
        t0 = cbm.RDTIM16()
        repeat 10
            sys.waitvsync()
        passed = cbm.RDTIM16() - t0
        txt.print("10 vsyncs: ")
        txt.print_bool(passed >= 10 and passed <= 11)
        txt.nl()
        ubyte lo, mid, hi
        lo, mid, hi = cbm.RDTIM()
        txt.print("rdtim: ")
        txt.print_bool(mkword(mid, lo) - t0 >= 10 and hi == 0)
        txt.nl()
        txt.print("entropy: ")
        txt.print_bool(sys.entropy() != sys.entropy())
        txt.nl()
    }
}
