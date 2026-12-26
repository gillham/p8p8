; Tile maps, tile sets and sprites of the F256: the cells and pixels are where they
; belong in the RAM (the chip's registers cannot be read back: what is on the screen is
; looked at in a picture, see lib/docs/f256_sdk.md).  The same on f256 and on f256flat.
%import textio
%import xmem
%import f256_tiles
%import f256_sprites

main {
    ubyte[64] solid
    ubyte[64] checks
    ubyte[64] frame
    ubyte[256] ball
    ubyte[8] back
    ubyte[40] numbers

    sub start() {
        void xmem.init()
        ; three tiles of 8 by 8 (tile 0 is left empty)
        ubyte i
        for i in 0 to 63 {
            solid[i] = 6
            checks[i] = if ((i >> 3) ^ i) & 1 == 0 5 else 13
            frame[i] = if i < 8 or i >= 56 or i & 7 == 0 or i & 7 == 7 1 else 0
        }
        long pixels = xmem.reserve("tiles", 64 * 4)
        f256_pixels.start()
        f256_pixels.fill(pixels, 64, 0)
        f256_tiles.tile(pixels, 1, &solid, true)
        f256_tiles.tile(pixels, 2, &checks, true)
        f256_tiles.tile(pixels, 3, &frame, true)
        f256_tiles.set(0, pixels, false)

        ; a map of 64 by 32 cells, on the layer in front
        long cells = xmem.reserve("map", 64 * 32 * 2)
        ubyte with = f256_tiles.attributes(0, 0)
        f256_video.default_colors(0)
        f256_tiles.map(0, cells, 64, 32, true)
        f256_tiles.clear(0, 1, with)
        ubyte x
        ubyte y
        for y in 2 to 27 {
            for x in 2 to 39
                f256_tiles.cell(0, x, y, if (x + y) & 3 == 0 3 else 2, with)
        }
        for i in 0 to 39
            numbers[i] = 3
        f256_tiles.row(0, 0, 29, &numbers, 40, with)
        f256_video.layers(f256_video.TILEMAP0, f256_video.TILEMAP1, f256_video.BITMAP0)

        ; a ball of 16 by 16, three times
        ubyte r
        for r in 0 to 15 {
            for i in 0 to 15 {
                word dx = (i as word) - 8
                word dy = (r as word) - 8
                ball[r * 16 + i] = if dx * dx + dy * dy < 60 7 else 0
            }
        }
        long shape = xmem.reserve("ball", 256)
        f256_sprites.pixels(shape, &ball, 256)
        for i in 0 to 2 {
            f256_sprites.define(i, shape, f256_sprites.SIZE16, 0, 0)
            f256_sprites.move(i, 60 + i * 80, 100 + i * 20)
            f256_sprites.show(i)
        }
        f256_sprites.move(2, -8, 40)             ; half off the screen's left edge
        ; one of the second 64, where the machine has them (a 2x core)
        f256_sprites.define(100, shape, f256_sprites.SIZE16, 0, 0)
        f256_sprites.move(100, 280, 200)
        f256_sprites.show(100)
        f256_video.show(f256_video.TEXT | f256_video.OVERLAY | f256_video.GRAPHICS | f256_video.TILES | f256_video.SPRITES)

        txt.print("cells ")
        txt.print_uwhex(f256_tiles.cell_get(0, 0, 0), false)
        txt.spc()
        txt.print_uwhex(f256_tiles.cell_get(0, 2, 2), false)
        txt.spc()
        txt.print_uwhex(f256_tiles.cell_get(0, 3, 2), false)
        txt.spc()
        txt.print_uwhex(f256_tiles.cell_get(0, 63, 31), false)
        txt.spc()
        txt.print_uwhex(f256_tiles.cell_get(0, 39, 29), false)
        txt.spc()
        txt.print_uwhex(f256_tiles.cell_get(0, 40, 29), false)
        txt.nl()
        f256_pixels.take(&back, pixels + 2 * 64, 8)
        txt.print("tile 2 ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(back[1])
        f256_pixels.take(&back, pixels + 3 * 64 + 8, 8)
        txt.print(" tile 3 ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(back[1])
        f256_pixels.take(&back, shape + 8 * 16 + 4, 8)
        txt.print(" ball ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(f256_pixels.get(shape))
        txt.nl()
        f256_tiles.scroll(0, 4, 0)
        txt.print("sprite control ")
        txt.print_ubhex(f256_sprites.control[1], false)
        f256_sprites.hide(1)
        txt.spc()
        txt.print_ubhex(f256_sprites.control[1], false)
        f256_sprites.show(1)
        txt.spc()
        txt.print_ubhex(f256_sprites.control[100], false)
        txt.print(" io ")
        txt.print_ubhex(f256.io_ctrl & %01000000, false)
        txt.nl()
        sys.wait(120)
        f256_sprites.hide_all()
        f256_tiles.map_off(0)
        f256_video.show(f256_video.TEXT)
        f256_pixels.done()
    }
}
