; sys.set_irq, sys.set_rasterirq, sys.update_rasterirq and sys.restore_irq on the MEGA65:
; a handler that lets the KERNAL's routine follow and one that does not, each for 30 frames.
%import textio
%zeropage basicsafe

main {
    uword @shared count
    bool @shared chain
    ubyte @shared seen_z

    sub handler() -> bool {
        count++
        cx16.r9L = @($dc00)         ; a CIA register, whatever the main program has at $dc00
        return chain
    }

    sub frames(ubyte n) {
        ; wait n frames by the hardware's counter
        repeat n {
            ubyte f = @($d7fa)
            while f == @($d7fa) {
                ; colour RAM writes meanwhile, as textio does them
                txt.setclr(79, 24, 1)
            }
        }
    }

    sub report(str what) {
        txt.print(what)
        txt.spc()
        txt.print_bool(count >= 28 and count <= 34)
        txt.spc()
        txt.print_ubhex(c64.IREQMASK & 15, true)
        txt.nl()
    }

    sub start() {
        txt.print("speed ")
        txt.print_ub(mega65.get_speed())
        txt.nl()
        uword old = cbm.CINV
        chain = true
        count = 0
        sys.set_irq(&handler)
        frames(30)
        report("irq chain")
        chain = false
        count = 0
        frames(30)
        report("irq alone")
        sys.restore_irq()
        count = 0
        frames(5)
        txt.print("restored ")
        txt.print_bool(count == 0 and cbm.CINV == old)
        txt.nl()
        chain = true
        count = 0
        sys.set_rasterirq(&handler, 100)
        frames(30)
        report("raster chain")
        chain = false
        count = 0
        sys.update_rasterirq(&handler, 300)
        frames(30)
        report("raster alone 300")
        sys.restore_irq()
        count = 0
        frames(5)
        txt.print("restored ")
        txt.print_bool(count == 0 and cbm.CINV == old)
        txt.spc()
        txt.print_ubhex(c64.IREQMASK & 15, true)
        txt.nl()
        ; left set at the end: the exit code takes it away
        sys.set_irq(&handler)
    }
}
