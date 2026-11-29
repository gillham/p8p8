%import textio
%zeropage basicsafe

; A layer's map kept in RAM: cells are written at any time, read back, and are in the
; picture chip's memory after the vertical blanks that it takes; with the text screen
; and both layers changing in every frame, each still arrives.
main {
    ubyte[32] solid = [$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    uword[4] @nosplit colours = [$0000, $03ff, $7c1f, $7fe0]
    const uword TILE = 1 + 2 * snes.TILE_PALETTE

    sub start() {
        ubyte i
        snes.queue_palette(32, &colours, 4)
        snes.queue_tiles(snes.VRAM_TILES + 16, &solid, 16)
        for i in 0 to 27 {
            snes.cell(1, i, i, TILE)
            snes.cell(2, 31 - i, i, TILE + snes.TILE_FLIP_H)
        }
        snes.cell(1, 31, 31, TILE + 5)
        txt.print_uwhex(snes.cell_get(1, 5, 5), false)
        txt.spc()
        txt.print_uwhex(snes.cell_get(2, 26, 5), false)
        txt.spc()
        txt.print_uwhex(snes.cell_get(1, 6, 5), false)
        txt.nl()
        sys.wait(3)
        check()
        ; all three change in every frame for a while
        for i in 0 to 19 {
            snes.cell(1, 0, 10, TILE + i)
            snes.cell(2, 0, 11, TILE + i)
            txt.setchr(27, 25, 'a' + i)
            sys.waitvsync()
        }
        sys.wait(3)
        check()
        snes.map_clear(2, 0)
        sys.wait(3)
        check()
    }

    sub check() {
        snes.screen_off()
        show(snes.tile_address(1, 5, 5))
        show(snes.tile_address(1, 31, 31))
        show(snes.tile_address(2, 26, 5))
        show(snes.tile_address(1, 0, 10))
        show(snes.tile_address(2, 0, 11))
        show(snes.VRAM_TEXT + (25 + 1) * 32 + 27 + 2)
        snes.screen_on()
        txt.nl()
    }

    sub show(uword address) {
        txt.print_uwhex(snes.vram_read(address), false)
        txt.spc()
    }
}
