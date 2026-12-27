; Something to look at and listen to on an F256: a tile map that scrolls behind text,
; sixteen balls that bounce (eight of them of the second set of sprites, where the
; machine has a 2x core) and a tone when the first one meets an edge.  It ends with
; a key, or after two minutes.  For f256 and f256flat.
%import textio
%import xmem
%import f256_tiles
%import f256_sprites
%import f256_sound

main {
    ubyte[64] solid
    ubyte[64] checks
    ubyte[64] frame
    ubyte[256] ball
    word[16] bx
    word[16] by
    word[16] dx
    word[16] dy
    ubyte[16] number

    sub start() {
        void xmem.init()
        ubyte i
        for i in 0 to 63 {
            solid[i] = 6
            checks[i] = if ((i >> 3) ^ i) & 1 == 0 6 else 14
            frame[i] = if i < 8 or i >= 56 or i & 7 == 0 or i & 7 == 7 11 else 6
        }
        long pixels = xmem.reserve("tiles", 64 * 4)
        f256_pixels.start()
        f256_pixels.fill(pixels, 64, 0)
        f256_tiles.tile(pixels, 1, &solid, true)
        f256_tiles.tile(pixels, 2, &checks, true)
        f256_tiles.tile(pixels, 3, &frame, true)
        f256_tiles.set(0, pixels, false)
        long cells = xmem.reserve("map", 64 * 40 * 2)
        ubyte with = f256_tiles.attributes(0, 0)
        f256_video.default_colors(0)
        ; (40 rows: the 30 of the screen and the 4 it scrolls by, with room to spare)
        f256_tiles.map(0, cells, 64, 40, true)
        f256_tiles.clear(0, 1, with)
        ubyte x
        ubyte y
        for y in 0 to 39 {
            for x in 0 to 63
                f256_tiles.cell(0, x, y, if (x + y) & 3 == 0 3 else 2, with)
        }
        f256_video.layers(f256_video.TILEMAP0, f256_video.TILEMAP1, f256_video.BITMAP0)

        ; two balls of 16 by 16: yellow, and red for the second set
        long shape = xmem.reserve("balls", 512)
        ubyte colour
        for colour in 0 to 1 {
            ubyte r
            for r in 0 to 15 {
                for i in 0 to 15 {
                    word ddx = (i as word) - 8
                    word ddy = (r as word) - 8
                    ubyte c = 0
                    if ddx * ddx + ddy * ddy < 60
                        c = if colour == 0 7 else 2
                    if ddx * ddx + ddy * ddy < 8
                        c = 1
                    ball[r * 16 + i] = c
                }
            }
            f256_sprites.pixels(shape + (colour as long) * 256, &ball, 256)
        }
        ubyte balls = 8
        if f256_sprites.count() > 64
            balls = 16
        for i in 0 to 15 {
            number[i] = i
            if i >= 8
                number[i] = 64 + i - 8
            bx[i] = 20 + (i as word) * 17
            by[i] = 30 + (i as word) * 11
            dx[i] = 1 + (i & 3) as word
            dy[i] = 1 + ((i >> 1) & 3) as word
        }
        for i in 0 to balls - 1 {
            long picture = shape
            if i >= 8
                picture = shape + 256
            f256_sprites.define(number[i], picture, f256_sprites.SIZE16, 0, 0)
            f256_sprites.move(number[i], bx[i], by[i])
            f256_sprites.show(number[i])
        }
        f256_video.show(f256_video.TEXT | f256_video.OVERLAY | f256_video.GRAPHICS | f256_video.TILES | f256_video.SPRITES)
        txt.color(1)
        txt.clear_screen()
        txt.print("p8p8 on the F256: tiles, sprites, sound\n")
        txt.print_ub(balls)
        txt.print(" balls (yellow: sprites 0-7, red: sprites 64-71)\n")
        txt.print("any key ends it")

        f256_sound.psg_quiet(f256_sound.PSG_BOTH)
        uword frames = 0
        uword scroll = 0
        ubyte tone = 0
        while frames < 7200 and cbm.GETIN2() == 0 {
            sys.waitvsync()
            for i in 0 to balls - 1 {
                bx[i] += dx[i]
                by[i] += dy[i]
                bool hit = false
                if bx[i] <= 0 or bx[i] >= 304 {
                    dx[i] = -dx[i]
                    hit = true
                }
                if by[i] <= 0 or by[i] >= 224 {
                    dy[i] = -dy[i]
                    hit = true
                }
                f256_sprites.move(number[i], bx[i], by[i])
                if hit and i == 0 {
                    f256_sound.psg_frequency(f256_sound.PSG_BOTH, 0, 440 + (frames & 255) * 2)
                    f256_sound.psg_volume(f256_sound.PSG_BOTH, 0, 12)
                    tone = 6
                }
            }
            if tone != 0 {
                tone--
                if tone == 0
                    f256_sound.psg_volume(f256_sound.PSG_BOTH, 0, 0)
            }
            scroll++
            if scroll == 32
                scroll = 0
            f256_tiles.scroll(0, scroll, scroll)
            frames++
        }
        f256_sound.psg_quiet(f256_sound.PSG_BOTH)
        f256_sprites.hide_all()
        f256_tiles.map_off(0)
        f256_video.show(f256_video.TEXT)
        f256_pixels.done()
        txt.clear_screen()
        txt.print("done\n")
    }
}
