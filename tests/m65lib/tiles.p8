; mega65_tiles and mega65_palette: a screen of tiles and text, read back; then the KERNAL's screen again.
%import textio
%import mega65_tiles
%import mega65_palette
%zeropage basicsafe

main {
    ubyte[192] pixels           ; three tiles
    ubyte[] colours = [255, 255, 0,   32, 64, 192,   255, 48, 48,   0, 160, 0]
    ubyte[80] log
    ubyte n

    sub put(uword v) {
        log[n] = lsb(v)
        n++
    }

    sub start() {
        ubyte i
        ; tile 0: empty.  tile 1: a frame of colour 32 around colour 33, a corner of 34.
        ; tile 2: an arrow of colour 35 on pixels of 255 (the cell's own colour)
        for i in 0 to 63 {
            pixels[i] = 0
            pixels[64 + i] = 33
            pixels[128 + i] = 255
        }
        for i in 0 to 7 {
            pixels[64 + i] = 32
            pixels[64 + 56 + i] = 32
            pixels[64 + i * 8] = 32
            pixels[64 + i * 8 + 7] = 32
            pixels[128 + i * 8 + i / 2] = 35
            pixels[128 + i] = 35
        }
        pixels[64 + 9] = 34
        pixels[64 + 10] = 34
        pixels[64 + 17] = 34
        mega65_palette.load(32, 4, &colours)
        c64.EXTCOL = 0
        c64.BGCOL0 = 0
        mega65_tiles.init(WIDTH, 25)
        mega65_tiles.load(0, &pixels, 3)
        ubyte x
        ubyte y
        for y in 2 to 24 {
            for x in 0 to WIDTH - 1 {
                mega65_tiles.cell(x, y, (x ^ y) & 1)
            }
        }
        mega65_tiles.text(1, 0, sc:"tiles and text 0123", 1)
        mega65_tiles.text(21, 0, sc:"in colours", 7)
        for i in 0 to 3 {
            mega65_tiles.cell(4 + i * 3, 6, 2)
            mega65_tiles.attr(4 + i * 3, 6, i << 6, 2 + i)
        }
        mega65_tiles.cell(WIDTH - 1, 24, 2)
        mega65_tiles.attr(WIDTH - 1, 24, 0, 5)
        put(mega65_tiles.cell_get(4, 6))
        put(mega65_tiles.cell_get(5, 5))
        put(mega65_tiles.cell_get(5, 4))
        put(mega65_tiles.cell_get(1, 0))
        put(msb(mega65_tiles.cell_get(1, 0)))
        ; tiles from far memory: the three again as tiles 100 to 102, by way of the attic RAM
        mega65_dma.copy(&pixels as long, $8030000, 192)
        mega65_tiles.load_far(100, $8030000, 3)
        mega65_dma.copy(mega65_tiles.TILE_ADDRESS + 101 * 64, &pixels as long, 64)
        put(pixels[0])
        put(pixels[9])
        put(pixels[63])
        mega65.wait_frames(5)
        mega65_tiles.done()
        txt.cls()
        for i in 0 to n-1 {
            txt.print_ub(log[i])
            txt.spc()
        }
        txt.nl()
        txt.print("text again")
        txt.nl()
    }
    const ubyte WIDTH = 40
}
