%import slate
%import benchbody
timer {
    ; The task's own processor time, which the kernel keeps in units of 32 us: here in
    ; units of 256 of those (8.192 ms), so that a word lasts for minutes.  Other tasks'
    ; time does not count, as it would with the system's ticks.
    const uword PER_SECOND = 122
    ubyte slot = 255

    sub now() -> uword {
        bool failed
        uword result
        if slot == 255 {
            uword me = slate.self()
            ubyte s
            for s in 0 to 15 {
                failed, result = slate.swi($14, s)
                if failed
                    break
                if cx16.r7 == me {
                    slot = s
                    break
                }
            }
        }
        failed, result = slate.swi($14, slot)
        return mkword(cx16.r3L, cx16.r2H)
    }
}
main {
    sub start() {
        txt.print("slot ")
        void timer.now()
        txt.print_ub(timer.slot)
        txt.nl()
        bench.run()
    }
}
