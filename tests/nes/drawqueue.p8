%import textio
%zeropage basicsafe

main {
    ubyte[16] ball                 ; a tile's picture, made at run time (it could be in the ROM)
    ubyte[4] stripe

    sub start() {
        ubyte i
        txt.print("Hello, NES! {~} [\\] `_^ |\n")
        txt.print("abcdefghijklmnopqrstuvwxyz\n")
        txt.rvs_on()
        txt.print("reversed")
        txt.rvs_off()
        txt.print(" plain\n")
        txt.print_ub(txt.width())
        txt.chrout('x')
        txt.print_ub(txt.height())
        txt.nl()
        txt.setchr(27, 25, '#')
        txt.setchr(0, 25, '#')
        txt.setchr(27, 0, '#')

        ; the background: a row and a column of tiles, a text, colours
        nes.queue_fill(4, 12, '=', 24)
        nes.queue_fill_down(4, 13, '!', 6)
        nes.queue_text(6, 14, "queued text")
        stripe[0] = 'a'
        stripe[1] = 'b'
        stripe[2] = 'c'
        stripe[3] = 'd'
        nes.queue_tiles_down(30, 13, &stripe, 4)
        nes.queue_tiles(6, 16, &stripe, 4)
        nes.queue_tile(31, 29, '+')
        nes.queue_palette(5, $16)           ; the second set's colour 1: red
        nes.queue_attribute(1, 3, %01010101)
        nes.await_draw_queue()

        ; a sprite: its picture into the sprites' table, its colour, its place
        for i in 0 to 7 {
            ball[i] = $3c
            ball[i+8] = 0
        }
        ball[0] = 0
        ball[7] = 0
        nes.queue_patterns(1, 1, &ball, 1)
        nes.queue_palette(17, $2a)
        nes.await_draw_queue()
        nes.sprite_tile(0, 1, 0)
        nes.sprite_position(0, 100, 150)
        nes.sprite_tile(1, 1, nes.SPRITE_FLIP_V)
        nes.sprite_position(1, 120, 150)
        nes.tone(0, 253, 8)
        sys.wait(10)
        nes.sound_off()
        txt.print("done\n")
    }
}
