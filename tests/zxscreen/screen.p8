; The zxspectrum target's screen, colours, pixels and clock: what is drawn is read back
; and printed (tests/zxscreen.sh sees what is printed).
%import textio
%import zx

main {
    sub show(ubyte value) {
        txt.print_ub(value)
        txt.spc()
    }

    sub start() {
        ; characters read back from their pictures, plain and inverted
        txt.print("Abc~ 09")
        txt.rvs_on()
        txt.print("Zz")
        txt.rvs_off()
        ubyte i
        ubyte[10] seen
        for i in 0 to 9
            seen[i] = txt.getchr(i, 0)
        txt.nl()
        for i in 0 to 9
            show(seen[i])
        txt.nl()
        ; the cursor
        txt.plot(20, 5)
        ubyte col
        ubyte row
        col, row = txt.get_cursor()
        txt.plot(0, 2)
        show(col)
        show(row)
        txt.column(7)
        show(txt.get_column())
        txt.chrout('x')
        txt.chrout(8)
        show(txt.get_column())
        show(txt.getchr(10, 2))
        txt.nl()
        ; colours: the ink, the paper, bright; a cell's own
        ubyte plain = zx.get_attr()
        txt.color(zx.RED)
        zx.paper(zx.YELLOW)
        zx.bright(true)
        txt.setchr(31, 23, '*')
        ubyte corner = txt.getclr(31, 23)
        ubyte star = txt.getchr(31, 23)
        zx.attr(plain)
        txt.setcc(30, 23, '#', 5)
        show(plain)
        show(corner)
        show(star)
        show(txt.getclr(30, 23))
        show(txt.getchr(30, 23))
        show(txt.getchr(29, 23))
        txt.nl()
        ; pixels
        txt.print_uw(zx.pixel_address(0, 0))
        txt.spc()
        txt.print_uw(zx.pixel_address(255, 191))
        txt.spc()
        txt.print_uw(zx.pixel_address(80, 100))
        txt.spc()
        zx.plot(83, 100)
        show(@(zx.pixel_address(80, 100)))
        txt.print_bool(zx.point(83, 100))
        txt.spc()
        txt.print_bool(zx.point(84, 100))
        zx.unplot(83, 100)
        txt.spc()
        txt.print_bool(zx.point(83, 100))
        txt.nl()
        ; the screen moves up at its end: 30 lines, then what the rows show
        txt.clear_screen()
        for i in 0 to 29 {
            txt.chrout('a' + i)
            txt.nl()
        }
        ubyte top = txt.getchr(0, 0)
        ubyte last = txt.getchr(0, 22)
        ubyte below = txt.getchr(0, 23)
        row = txt.get_row()
        txt.clear_screen()
        show(top)
        show(last)
        show(below)
        show(row)
        show(txt.getchr(0, 0))
        txt.nl()
        ; the clock: sixty 60ths are fifty of the ROM's interrupts, and about 60 ticks
        uword frames = zx.FRAMES
        uword ticks = sys.ticks()
        sys.wait(60)
        frames = zx.FRAMES - frames
        ticks = sys.ticks() - ticks
        txt.print_bool(frames >= 50 and frames <= 51)
        txt.spc()
        txt.print_bool(ticks >= 59 and ticks <= 62)
        txt.nl()
        ; the keys: none is down
        show(zx.key_row(0))
        show(txt.getkey())
        txt.print_bool(zx.break_pressed())
        txt.nl()
    }
}
