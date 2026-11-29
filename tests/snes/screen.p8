%import textio
%zeropage basicsafe

; The text screen: it scrolls, what is on it can be read back, a cell has a colour.
main {
    sub start() {
        ubyte i
        for i in 0 to 39 {
            txt.print("line ")
            txt.print_ub(i)
            txt.print(" abcdefghijklmnopqrstuvw")
            txt.nl()
        }
        txt.print("end")
        ; (a line of 31 characters takes two rows: row 0 is the start of line 28 now)
        txt.nl()
        show(0)
        show(24)
        txt.color(4)
        txt.rvs_on()
        txt.print("yellow")
        txt.rvs_off()
        txt.color(0)
        txt.nl()
        txt.print_ub(txt.getchr(0, txt.get_row() - 1))
        txt.spc()
        txt.print_ub(txt.getclr(0, txt.get_row() - 1))
        txt.spc()
        txt.print_ub(txt.getclr(6, txt.get_row() - 1))
        txt.nl()
        txt.setchr(27, 0, '#')
        txt.setclr(27, 0, 2)
        txt.print_ub(txt.getchr(27, 0))
        txt.spc()
        txt.print_ub(txt.getclr(27, 0))
        txt.spc()
        txt.print_ub(txt.width())
        txt.spc()
        txt.print_ub(txt.height())
        txt.nl()
        txt.plot(10, 12)
        txt.print("middle")
        txt.print_ub(txt.get_column())
        txt.spc()
        txt.print_ub(txt.get_row())
        txt.plot(0, 25)
        txt.print_ub(snes.frames_lo + 1 - snes.frames_lo)     ; (the clock's cell is there)
        txt.nl()
    }

    sub show(ubyte line) {
        ubyte x
        for x in 0 to 7
            txt.chrout(txt.getchr(x, line))
        txt.nl()
    }
}
