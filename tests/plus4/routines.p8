; Plus/4: the routines of its syslib and textio that name the machine's registers
; must assemble (three of them named the C64's once).  The Makefile's test builds this.
%import textio
%zeropage basicsafe

main {
    sub handler() -> bool {
        return false
    }

    sub start() {
        sys.set_rasterirq(&handler, 100)
        sys.update_rasterirq(&handler, 280)
        sys.set_rasterline(120)
        sys.restore_irq()
        sys.set_irq(&handler)
        sys.restore_irq()
        sys.waitrasterline(270)
        sys.waitvsync()
        sys.waitrastborder()
        sys.set_irqd()
        plus4.banks(0)
        cx16.r0L = plus4.getbanks()
        plus4.banks(1)
        sys.clear_irqd()
        txt.clear_screencolors(2)
        txt.setclr(3, 5, 2)
        txt.setcc(4, 6, sc:'y', 5)
        txt.print_ub(cbm.SFDX)
        txt.nl()
    }
}
