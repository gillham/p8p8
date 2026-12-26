; txt.print on the F256 with flat memory writes a run of characters straight into the
; screen's two matrices: over a row's end, with new lines in the text, in the last row
; (which scrolls), inverse, and what the cells and their colours are afterwards.
%import textio
%zeropage basicsafe

main {
    sub start() {
        txt.clear_screen()
        txt.print("plain")
        txt.nl()
        ; over the end of the row: 100 characters from column 0
        txt.print("0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789")
        txt.nl()
        ; exactly to the row's end, and the next text begins the next row
        txt.print("01234567890123456789012345678901234567890123456789012345678901234567890123456789")
        txt.print("next")
        txt.nl()
        txt.print("two\nlines")
        txt.print("")
        txt.print("!")
        txt.nl()
        f256.inverse_mode = 1
        txt.print("inverse")
        f256.inverse_mode = 0
        txt.print(" and not")
        txt.nl()
        txt.color(1)
        txt.print("white")
        txt.color(14)
        txt.nl()
        ; from the middle of a row
        txt.plot(70, 12)
        txt.print("wraps here and goes on")
        txt.nl()
        cells(0, 1)
        cells(79, 1)
        cells(0, 2)
        cells(79, 3)
        cells(0, 4)
        cells(0, 7)
        cells(8, 7)
        cells(0, 8)
        cells(79, 12)
        cells(0, 13)
        txt.nl()
        ; the last row scrolls when its end is reached
        txt.plot(75, 59)
        txt.print("scroll!")
        txt.print(" after")
        txt.nl()
        cells(0, 58)
        cells(79, 57)
        txt.nl()
    }

    sub cells(ubyte col, ubyte row) {
        txt.chrout(txt.getchr(col, row))
        txt.print_ubhex(txt.getclr(col, row), false)
        txt.spc()
    }
}
