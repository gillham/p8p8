%import textio
%zeropage basicsafe

; A layer's copy held back: what is written into it stays in RAM until
; snes.map_changed(), which also sends what a program wrote into the copy itself.
; And the library's font by its public name.
main {
    sub start() {
        snes.map_hold(1)
        snes.cell(1, 3, 3, $0123)
        sys.wait(4)
        check()                         ; not sent
        snes.map_changed(1)
        while snes.map_dirty & 1 != 0
            sys.waitvsync()
        check()                         ; sent
        pokew(snes.MAP2_COPY + (4 * 32 + 4) * 2, $0345)
        sys.wait(4)
        check()                         ; written behind the library's back: not sent
        snes.map_changed(2)
        sys.wait(4)
        check()
        snes.cell(1, 3, 3, $0111)       ; no longer held
        sys.wait(4)
        check()
        uword font = snes.font()
        txt.print_ubhex(font[8 * 'A' + 1], false)
        txt.spc()
        txt.print_ubhex(font[8 * ' '], false)
        txt.nl()
    }

    sub check() {
        snes.screen_off()
        txt.print_uwhex(snes.vram_read(snes.tile_address(1, 3, 3)), false)
        txt.spc()
        txt.print_uwhex(snes.vram_read(snes.tile_address(2, 4, 4)), false)
        txt.nl()
        snes.screen_on()
    }
}
