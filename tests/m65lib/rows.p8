; mega65_tiles with more and fewer rows than the KERNAL's 25: the rows the chip draws,
; how far the borders and the picture's top moved, and all of it back after done().
%import textio
%import mega65_tiles
%zeropage basicsafe

main {
    uword[24] log
    ubyte n
    uword top0
    uword bottom0
    uword y0

    sub top() -> uword {
        return mkword(mega65.TBDRPOSMSB & 15, mega65.TBDRPOS)
    }
    sub bottom() -> uword {
        return mkword(mega65.BBDRPOSMSB & 15, mega65.BBDRPOS)
    }
    sub text_y() -> uword {
        return mkword(mega65.TEXTYPOSMSB & 15, mega65.TEXTYPOS)
    }

    ; the rows, and the three places against where the KERNAL has them
    sub note() {
        log[n] = mega65.DISPROWS
        log[n + 1] = top0 - top()
        log[n + 2] = bottom() - bottom0
        log[n + 3] = y0 - text_y()
        n += 4
    }

    sub start() {
        top0 = top()
        bottom0 = bottom()
        y0 = text_y()
        mega65_tiles.init(40, 30)
        mega65_tiles.cell(39, 29, 0)
        note()
        mega65_tiles.init(40, 30)               ; again, without done()
        note()
        mega65_tiles.init(40, 20)
        note()
        mega65_tiles.init_map(40, 60, 40)       ; a map: the KERNAL's rows
        note()
        mega65_tiles.seen(28)
        mega65_tiles.scroll(12, 12)             ; between cells: a row more
        note()
        mega65_tiles.done()
        note()
        txt.cls()
        ubyte i
        for i in 0 to n - 1 {
            txt.print_w(log[i] as word)
            if i % 4 == 3
                txt.nl()
            else
                txt.spc()
        }
    }
}
