; The Picocomputer 6502's video (make rp6502cmp): a map of tiles with a palette of its
; own, scrolled and wrapped; a bar of coloured text on the plane above; plain sprites,
; custom sprites (doubled, flipped) and a sprite of 16 bits a pixel.  The picture after
; 60 frames is compared by its check sum (scene.crc); it was looked at when that was
; written.

%import textio
%import rp6502_vga
%zeropage basicsafe

; XRAM: $0000 the tile map (40 by 30), $0600 the tiles (4 of 8 by 8, 4 bits a pixel),
; $0700 the tiles' palette, $0800 the cells of text (40 by 4, 3 bytes each), $1000
; sprite pictures, $1400 a sprite palette, $2000 a 16-bit picture, $fe00 the configs
; and the sprite arrays.
main {
    const uword MAP = $0000
    const uword TILES = $0600
    const uword TILEPAL = $0700
    const uword CELLS = $0800
    const uword IMAGES = $1000
    const uword SPRITEPAL = $1400
    const uword IMAGE16 = $2000
    const uword MAP_CONFIG = $fe00
    const uword TEXT_CONFIG = $fe10
    const uword SPRITE_ARRAY = $fe20
    const uword CUSTOM_ARRAY = $fe40
    const uword ARRAY16 = $fe60

    sub start() {
        bool ok = rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)

        ; four tiles: empty, full, a checker, a frame
        ubyte t
        ubyte row
        for row in 0 to 7 {
            ubyte k
            for k in 0 to 3 {
                rp6502_xram.poke8(TILES + row * 4 + k, 0)
                rp6502_xram.poke8(TILES + 32 + row * 4 + k, $11)
                rp6502_xram.poke8(TILES + 64 + row * 4 + k, if row & 1 == 0 $23 else $32)
                ubyte edge = $03
                if row == 0 or row == 7
                    edge = $33
                else if k == 0
                    edge = $30
                else if k == 3
                    edge = $03
                else
                    edge = $00
                rp6502_xram.poke8(TILES + 96 + row * 4 + k, edge)
            }
        }
        rp6502_vga.palette_set(TILEPAL, 0, rp6502_vga.color(0, 0, 64))
        rp6502_vga.palette_set(TILEPAL, 1, rp6502_vga.color(0, 160, 0))
        rp6502_vga.palette_set(TILEPAL, 2, rp6502_vga.color(200, 200, 0))
        rp6502_vga.palette_set(TILEPAL, 3, rp6502_vga.color(255, 255, 255))
        uword cell
        for cell in 0 to 40 * 30 - 1
            rp6502_xram.poke8(MAP + cell, (lsb(cell) + lsb(cell / 40)) & 3)
        rp6502_vga.tiles_config(MAP_CONFIG, 40, 30, MAP, TILEPAL, TILES)
        rp6502_vga.position(MAP_CONFIG, -4, 0)
        rp6502_vga.wrap(MAP_CONFIG, true, false)
        ok = ok and rp6502_vga.tiles(rp6502_vga.BPP4, MAP_CONFIG, 0, 0, 0)

        ; a status bar of text on plane 1, in the built-in font and palette
        str words = "score 0042   prog8 on the rp6502"
        for cell in 0 to 40 * 4 - 1 {
            ubyte glyph = ' '
            if cell >= 44 and cell < 44 + len(words)
                glyph = words[lsb(cell - 44)]
            rp6502_xram.poke8(CELLS + cell * 3, glyph)
            rp6502_xram.poke8(CELLS + cell * 3 + 1, 15)
            rp6502_xram.poke8(CELLS + cell * 3 + 2, if cell < 80 4 else 1)
        }
        rp6502_vga.chars_config(TEXT_CONFIG, 40, 4, CELLS, rp6502_vga.BUILTIN, rp6502_vga.BUILTIN)
        rp6502_vga.position(TEXT_CONFIG, 0, 208)
        ok = ok and rp6502_vga.chars(rp6502_vga.BPP8, TEXT_CONFIG, 1, 208, 240)

        ; three plain sprites of 16 by 16, 4 bits: a diamond in a palette of their own
        for row in 0 to 15 {
            ubyte col
            for col in 0 to 7 {
                ubyte left = pixel(col * 2, row)
                ubyte right = pixel(col * 2 + 1, row)
                rp6502_xram.poke8(IMAGES + row * 8 + col, (left << 4) | right)
            }
        }
        rp6502_vga.palette_set(SPRITEPAL, 0, 0)                 ; (transparent)
        rp6502_vga.palette_set(SPRITEPAL, 1, rp6502_vga.color(255, 0, 0))
        rp6502_vga.palette_set(SPRITEPAL, 2, rp6502_vga.color(255, 255, 255))
        for t in 0 to 2
            rp6502_vga.sprite(SPRITE_ARRAY, t, 40 + t * 60 as word, 60 + t * 12 as word, IMAGES, SPRITEPAL)
        rp6502_vga.sprite_move(SPRITE_ARRAY, 2, rp6502_vga.SPRITE_SIZE, -6, 100)
        ok = ok and rp6502_vga.sprites(rp6502_vga.BPP4 | rp6502_vga.SPRITES_16X16, SPRITE_ARRAY, 3, 0, 0, 0)

        ; two custom sprites of the same picture on plane 1: doubled, and flipped
        rp6502_vga.csprite(CUSTOM_ARRAY, 0, 200, 40, IMAGES, SPRITEPAL, 16, 16, rp6502_vga.BPP4 | rp6502_vga.SPRITE_HDOUBLE | rp6502_vga.SPRITE_VDOUBLE)
        rp6502_vga.csprite(CUSTOM_ARRAY, 1, 250, 120, IMAGES, SPRITEPAL, 16, 8, rp6502_vga.BPP4 | rp6502_vga.SPRITE_VFLIP)
        ok = ok and rp6502_vga.sprites(rp6502_vga.SPRITES_CUSTOM, CUSTOM_ARRAY, 2, 1, 0, 0)

        ; one sprite of 16 bits a pixel, 8 by 8, on plane 2: a gradient
        for row in 0 to 7 {
            ubyte col2
            for col2 in 0 to 7
                rp6502_xram.poke16(IMAGE16 + (row * 8 + col2) * $0002, rp6502_vga.color(row * 36, col2 * 36, 128))
        }
        rp6502_vga.sprite16(ARRAY16, 0, 150, 150, IMAGE16, 3)
        ok = ok and rp6502_vga.sprites16(0, ARRAY16, 1, 2, 0, 0)

        if not ok
            rp6502_vga.position(MAP_CONFIG, 100, 100)       ; (a picture that is plainly wrong)
        repeat {
            sys.waitvsync()
        }
    }

    ; a diamond with a white middle
    sub pixel(ubyte x, ubyte y) -> ubyte {
        byte dx = (x as byte) - 8
        byte dy = (y as byte) - 8
        ubyte far = abs(dx) + abs(dy)
        if far < 3
            return 2
        if far < 8
            return 1
        return 0
    }
}
