; mega65.on_vblank, mega65.frames, wait_frames, and arithmetic inside the frame routine.
%import textio
%zeropage basicsafe
main {
    uword @shared ticks
    sub tick() {
        ticks++
        ; arithmetic inside the interrupt, on the registers the main program is using
        cx16.r9 = ticks * 7
    }
    sub start() {
        txt.print_bool(mega65.is_ntsc())
        txt.nl()
        mega65.on_vblank(&tick)
        uword bad = 0
        uword a = 1
        uword first = mega65.frames
        while mega65.frames - first < 50 {
            a = (a + 3) & 1023
            uword b = a * 5
            if b / 5 != a
                bad++
        }
        mega65.on_vblank(0)
        txt.print_uw(ticks)
        txt.spc()
        txt.print_uw(bad)
        txt.spc()
        mega65.MULTINA = 100000
        mega65.MULTINB = 3000
        txt.print_l(mega65.MULTOUT)
        txt.nl()
        uword f = mega65.frames
        mega65.wait_frames(20)
        f = mega65.frames - f
        txt.print_bool(f == 19 or f == 20)
        txt.nl()
        sys.restore_irq()
        f = mega65.frames
        mega65.wait_frames(3)
        txt.print_uw(mega65.frames - f)
        txt.nl()
    }
}
