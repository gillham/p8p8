%import textio

; Tiles, cells of both layers, colours, scrolling and sprites: what is written to the
; picture chip is read back from it.
main {
    ubyte[32] solid = [$11,$11,$11,$11, $12,$22,$22,$21, $12,$33,$33,$21, $12,$33,$33,$21,
                       $12,$33,$33,$21, $12,$33,$33,$21, $12,$22,$22,$21, $11,$11,$11,$11]
    uword[4] colours = [$0000, $000e, $00e0, $0e00]
    uword[5] rowdata = [1, 2, 3, 4, 5]

    sub start() {
        genesis.palette(16, &colours, 4)
        genesis.tiles(1, &solid, 1)
        txt.print_uwhex(genesis.vram_read(32), false)
        txt.spc()
        txt.print_uwhex(genesis.vram_read(36), false)
        txt.nl()
        const uword BRICK = 1 + genesis.TILE_PALETTE
        genesis.cell(genesis.LAYER_B, 3, 4, BRICK)
        genesis.cell(genesis.LAYER_A, 10, 20, BRICK + genesis.TILE_FLIP_H)
        txt.print_uwhex(genesis.cell_get(genesis.LAYER_B, 3, 4), false)
        txt.spc()
        txt.print_uwhex(genesis.cell_get(genesis.LAYER_A, 10, 20), false)
        txt.spc()
        txt.print_uwhex(genesis.cell_address(genesis.LAYER_B, 3, 4), false)
        txt.nl()
        genesis.cells(genesis.LAYER_B, 5, 6, &rowdata, 5)
        genesis.cells_down(genesis.LAYER_B, 20, 6, &rowdata, 5)
        txt.print_uw(genesis.cell_get(genesis.LAYER_B, 9, 6))
        txt.spc()
        txt.print_uw(genesis.cell_get(genesis.LAYER_B, 20, 10))
        txt.spc()
        txt.print_uw(genesis.cell_get(genesis.LAYER_B, 21, 6))
        txt.nl()
        genesis.vram_fill(genesis.cell_address(genesis.LAYER_B, 0, 12), BRICK, 40)
        txt.print_uwhex(genesis.cell_get(genesis.LAYER_B, 39, 12), false)
        txt.spc()
        txt.print_uwhex(genesis.cell_get(genesis.LAYER_B, 40, 12), false)
        txt.nl()
        genesis.scroll(genesis.LAYER_B, 4, 2)
        txt.print_uwhex(genesis.vram_read(genesis.VRAM_HSCROLL + 2), false)
        txt.nl()
        ; sprites: the list is in the chip after a vertical blank
        genesis.sprite(0, 100, 50, BRICK)
        genesis.sprite_size(0, 2, 2)
        genesis.sprite(1, -8, 60, BRICK)
        sys.wait(2)
        uword at
        for at in 0 to 14 step 2 {
            txt.print_uwhex(genesis.vram_read(genesis.VRAM_SPRITES + at), false)
            txt.spc()
        }
        txt.nl()
        genesis.sprite_hide(0)
        sys.wait(2)
        txt.print_uwhex(genesis.vram_read(genesis.VRAM_SPRITES), false)
        txt.nl()
        ; the text reads back
        txt.plot(5, 9)
        txt.color(2)
        txt.print("Abc")
        txt.color(0)
        txt.plot(0, 10)
        txt.chrout(txt.getchr(6, 9))
        txt.print_ub(txt.getclr(6, 9))
        txt.print_ub(txt.getclr(0, 0))
        txt.nl()
        genesis.map_clear(genesis.LAYER_B, 0)
        txt.print_uw(genesis.cell_get(genesis.LAYER_B, 3, 4))
        txt.nl()
    }
}
