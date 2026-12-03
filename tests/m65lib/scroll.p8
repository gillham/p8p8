; mega65_tiles with a map larger than the picture: what scroll() gives the picture chip, and
; cells at the far end of the map.
%import textio
%import mega65_tiles
%zeropage basicsafe

main {
    uword[12] log
    ubyte n

    sub snap() {
        log[n] = peekw($d060)
        log[n+1] = peekw($d064)
        log[n+2] = mega65.CHRCOUNT
        n += 3
    }

    sub start() {
        uword x0 = mkword(mega65.TEXTXPOSMSB & 15, mega65.TEXTXPOS)
        uword y0 = mkword(mega65.TEXTYPOSMSB & 15, mega65.TEXTYPOS)
        mega65_tiles.init_map(40, 60, 40)
        mega65_tiles.cell(59, 39, 5)
        mega65_tiles.char(58, 39, sc:'x', 3)
        uword far1 = mega65_tiles.cell_get(59, 39)
        uword far2 = mega65_tiles.cell_get(58, 39) + mega65_tiles.FIRST_CHARACTER
        snap()
        mega65_tiles.scroll(83, 45)
        snap()
        uword dx = x0 - mkword(mega65.TEXTXPOSMSB & 15, mega65.TEXTXPOS)
        uword dy = y0 - mkword(mega65.TEXTYPOSMSB & 15, mega65.TEXTYPOS)
        mega65_tiles.scroll(160, 120)
        snap()
        mega65_tiles.done()
        bool back = x0 == mkword(mega65.TEXTXPOSMSB & 15, mega65.TEXTXPOS) and y0 == mkword(mega65.TEXTYPOSMSB & 15, mega65.TEXTYPOS)
        txt.cls()
        ubyte i
        for i in 0 to n-1 {
            txt.print_uwhex(log[i], true)
            txt.spc()
            if i % 3 == 2
                txt.nl()
        }
        txt.print_uw(dx)
        txt.spc()
        txt.print_uw(dy)
        txt.spc()
        txt.print_uw(far1)
        txt.spc()
        txt.print_uw(far2)
        txt.spc()
        txt.print_bool(back)
        txt.nl()
    }
}
