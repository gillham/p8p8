%import textio
%zeropage basicsafe

; Tiles, the draw queue, sprites and the palettes: what is sent is read back from the
; picture chip's memory while nothing is shown.
main {
    ; (what goes to the chip as words must be an array whose words are whole: @nosplit)
    ; a tile of 16 colours is 32 bytes: eight rows of bit planes 0 and 1, then of 2 and 3
    ubyte[32] solid = [$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0,$ff,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    ubyte[32] checks = [$55,$ff,$aa,$ff,$55,$ff,$aa,$ff,$55,$ff,$aa,$ff,$55,$ff,$aa,$ff, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    uword[4] @nosplit colours = [$0000, $03ff, $7c1f, $7fe0]
    uword[5] @nosplit row = [1 + 2 * snes.TILE_PALETTE, 2 + 2 * snes.TILE_PALETTE, 1 + 2 * snes.TILE_PALETTE,
                    2 + 2 * snes.TILE_PALETTE + snes.TILE_FLIP_H, 1 + 2 * snes.TILE_PALETTE]

    sub start() {
        txt.print("tiles and sprites\n")
        snes.queue_palette(32, &colours, 4)             ; palette 2 of the layers
        snes.queue_palette(128, &colours, 4)            ; palette 0 of the sprites
        snes.queue_tiles(snes.VRAM_TILES + 16, &solid, 16)
        snes.queue_tiles(snes.VRAM_TILES + 32, &checks, 16)
        snes.queue_tiles(snes.VRAM_SPRITES + 16, &checks, 16)
        snes.queue_tiles(snes.VRAM_SPRITES + 32, &solid, 16)
        snes.queue_tiles(snes.VRAM_SPRITES + 16 * 16 + 16, &solid, 16)
        snes.queue_tiles(snes.VRAM_SPRITES + 17 * 16 + 16, &checks, 16)
        snes.queue_fill(snes.tile_address(1, 4, 10), 1 + 2 * snes.TILE_PALETTE, 8)
        snes.queue_fill_down(snes.tile_address(1, 20, 5), 2 + 2 * snes.TILE_PALETTE, 6)
        snes.queue_tiles(snes.tile_address(2, 6, 14), &row, 5)
        snes.queue_tiles_down(snes.tile_address(2, 26, 14), &row, 5)
        snes.queue_tile(snes.tile_address(1, 31, 27), 1 + 2 * snes.TILE_PALETTE)
        snes.queue_fill(snes.tile_address(1, 0, 20), 0, 0)      ; nothing
        snes.scroll2_x = 4
        snes.scroll2_y = 2

        snes.sprite_tile(0, 1, snes.SPRITE_FRONT)
        snes.sprite_position(0, 100, 80)
        snes.sprite_tile(1, 1, snes.SPRITE_FRONT | snes.SPRITE_FLIP_H)
        snes.sprite_large(1, true)
        snes.sprite_position(1, 140, 80)
        snes.sprite_tile(5, 2, snes.SPRITE_FRONT)
        snes.sprite_position(5, -4 as uword, 120)
        snes.sprite_tile(6, 2, snes.SPRITE_FRONT)
        snes.sprite_position(6, 200, 120)
        snes.sprite_hide(6)

        snes.await_draw_queue()
        sys.waitvsync()
        sys.waitvsync()
        snes.screen_off()
        txt.print("map 1: ")
        show(snes.tile_address(1, 3, 10))
        show(snes.tile_address(1, 4, 10))
        show(snes.tile_address(1, 11, 10))
        show(snes.tile_address(1, 12, 10))
        show(snes.tile_address(1, 20, 4))
        show(snes.tile_address(1, 20, 5))
        show(snes.tile_address(1, 20, 10))
        show(snes.tile_address(1, 20, 11))
        show(snes.tile_address(1, 31, 27))
        txt.nl()
        txt.print("map 2: ")
        show(snes.tile_address(2, 6, 14))
        show(snes.tile_address(2, 9, 14))
        show(snes.tile_address(2, 10, 14))
        show(snes.tile_address(2, 26, 15))
        show(snes.tile_address(2, 26, 17))
        show(snes.tile_address(2, 26, 18))
        show(snes.tile_address(2, 26, 19))
        txt.nl()
        txt.print("tiles: ")
        show(snes.VRAM_TILES + 16)
        show(snes.VRAM_TILES + 32)
        show(snes.VRAM_TILES + 33)
        show(snes.VRAM_SPRITES + 16)
        show(snes.VRAM_FONT + 8 * ('A' as uword))
        txt.nl()
        txt.print("colours: ")
        snes.CGADD = 33
        ubyte low = @($213b)
        txt.print_uwhex(mkword(@($213b) & $7f, low), false)
        txt.spc()
        snes.CGADD = 131
        low = @($213b)
        txt.print_uwhex(mkword(@($213b) & $7f, low), false)
        txt.nl()
        txt.print("sprites: ")
        ubyte i
        snes.OAMADDL = 0
        snes.OAMADDH = 0
        for i in 0 to 7 {
            txt.print_ubhex(@($2138), false)
            txt.spc()
        }
        snes.OAMADDL = 5 * 2
        for i in 0 to 7 {
            txt.print_ubhex(@($2138), false)
            txt.spc()
        }
        snes.OAMADDL = 0
        snes.OAMADDH = 1
        txt.print_ubhex(@($2138), false)
        txt.spc()
        txt.print_ubhex(@($2138), false)
        txt.nl()
        snes.screen_on()

        ; more than a blank has the time for: the queue takes it in parts
        for i in 0 to 27
            snes.queue_fill(snes.tile_address(2, 0, i), 2 + 2 * snes.TILE_PALETTE + snes.TILE_FRONT, 32)
        snes.queue_tiles(snes.tile_address(2, 6, 14), &row, 5)
        snes.await_draw_queue()
        snes.layers(snes.LAYER_1 | snes.LAYER_3 | snes.LAYER_SPRITES)
        snes.hide_sprites()
        snes.sprite_tile(0, 1, snes.SPRITE_FRONT)
        snes.sprite_position(0, 100, 80)
        sys.waitvsync()
        snes.screen_off()
        txt.print("after: ")
        show(snes.tile_address(2, 31, 27))
        show(snes.tile_address(2, 6, 14))
        show(snes.tile_address(2, 5, 14))
        snes.OAMADDL = 2
        snes.OAMADDH = 0
        txt.print_ubhex(@($2138), false)
        txt.print_ubhex(@($2138), false)
        txt.spc()
        snes.OAMADDL = 0
        snes.OAMADDH = 1
        txt.print_ubhex(@($2138), false)
        txt.nl()
        snes.layers(snes.LAYER_1 | snes.LAYER_2 | snes.LAYER_3 | snes.LAYER_SPRITES)
        snes.screen_on()
        snes.sprite_tile(1, 1, snes.SPRITE_FRONT | snes.SPRITE_FLIP_H)
        snes.sprite_large(1, true)
        snes.sprite_position(1, 140, 80)
        sys.waitvsync()
    }

    sub show(uword address) {
        txt.print_uwhex(snes.vram_read(address), false)
        txt.spc()
    }
}
