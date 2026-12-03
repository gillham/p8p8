; mega65_fb: boxes and sprites drawn on the hidden page and read back pixel by pixel; the two pages.
%import textio
%import mega65_fb
%import mega65_palette
%zeropage basicsafe

main {
    ubyte[] colours = [255, 255, 0,   32, 64, 192,   255, 48, 48,   0, 160, 0,   255, 255, 255]
    ubyte[90] log
    ubyte n
    const long SHEET = $8040000         ; in the attic RAM: 64 bytes a row
    ubyte[64] line

    sub put(ubyte v) {
        log[n] = v
        n++
    }

    sub start() {
        ubyte i
        ubyte j
        mega65_palette.load(32, 5, &colours)
        c64.EXTCOL = 0
        c64.BGCOL0 = 0
        ; a sheet of two pictures of 16 by 16: a ball (colour 34 in a ring of 36, corners 0)
        ; at 0, 0 and a chequer of 33 and 35 at 16, 0
        for j in 0 to 15 {
            for i in 0 to 15 {
                ubyte c = 34
                if i == 0 or i == 15 or j == 0 or j == 15
                    c = 36
                if (i < 3 or i > 12) and (j < 3 or j > 12)
                    c = 0
                line[i] = c
                line[16 + i] = if (i ^ j) & 4 == 0 33 else 35
            }
            mega65_dma.copy(&line as long, SHEET + j * $0040, 64)
        }
        mega65_fb.init(COLUMNS, ROWS)
        mega65_fb.sheet(SHEET, 64)
        ; on the hidden page: boxes that start and end inside and on the edges of characters
        mega65_fb.clear(0)
        mega65_fb.box(0, 0, mega65_fb.width, 1, 32)
        mega65_fb.box(0, mega65_fb.height - 1, mega65_fb.width, 1, 32)
        mega65_fb.box(8, 8, 16, 16, 33)
        mega65_fb.box(29, 11, 21, 30, 34)
        mega65_fb.box(60, 5, 3, 3, 35)
        mega65_fb.pixel(61, 6, 32)
        mega65_fb.sprite(70, 20, 16, 16, 0, 0)          ; opaque: the corners are colour 0
        mega65_fb.sprite(90, 21, 16, 16, 16, 0)
        mega65_fb.transparent(0)
        mega65_fb.sprite(40, 30, 16, 16, 0, 0)          ; over the box of 34: its corners show the box
        mega65_fb.sprite(100, 50, 8, 5, 20, 3)          ; a piece of the chequer
        put(mega65_fb.pixel_get(0, 0))
        put(mega65_fb.pixel_get(mega65_fb.width - 1, mega65_fb.height - 1))
        put(mega65_fb.pixel_get(8, 8))
        put(mega65_fb.pixel_get(23, 23))
        put(mega65_fb.pixel_get(24, 24))
        put(mega65_fb.pixel_get(28, 11))
        put(mega65_fb.pixel_get(29, 11))
        put(mega65_fb.pixel_get(49, 40))
        put(mega65_fb.pixel_get(50, 40))
        put(mega65_fb.pixel_get(29, 41))
        put(mega65_fb.pixel_get(61, 6))
        put(mega65_fb.pixel_get(62, 7))
        put(mega65_fb.pixel_get(70, 20))
        put(mega65_fb.pixel_get(71, 23))
        put(mega65_fb.pixel_get(78, 28))
        put(mega65_fb.pixel_get(85, 35))
        put(mega65_fb.pixel_get(90, 21))
        put(mega65_fb.pixel_get(94, 21))
        put(mega65_fb.pixel_get(40, 30))
        put(mega65_fb.pixel_get(43, 33))
        put(mega65_fb.pixel_get(48, 38))
        put(mega65_fb.pixel_get(100, 50))
        put(mega65_fb.pixel_get(107, 54))
        put(mega65_fb.pixel_get(108, 54))
        put(255)
        ; the page that is shown was not touched
        mega65_fb.draw_on_shown(true)
        put(mega65_fb.pixel_get(8, 8))
        mega65_fb.draw_on_shown(false)
        mega65_fb.flip_pages()
        mega65_fb.draw_on_shown(true)
        put(mega65_fb.pixel_get(8, 8))
        mega65_fb.draw_on_shown(false)
        put(mega65_fb.pixel_get(8, 8))
        put(255)
        if WAIT {
            repeat {
            }
        }
        ; how long: 100 transparent sprites of 16 by 16, and 100 boxes of 16 by 16
        ubyte f = mega65.FRAMECOUNT
        repeat 100
            mega65_fb.sprite(43, 61, 16, 16, 0, 0)
        ubyte sprites = mega65.FRAMECOUNT - f
        f = mega65.FRAMECOUNT
        repeat 100
            mega65_fb.box(43, 61, 16, 16, 33)
        ubyte boxes = mega65.FRAMECOUNT - f
        f = mega65.FRAMECOUNT
        repeat 10
            mega65_fb.clear(0)
        ubyte clears = mega65.FRAMECOUNT - f
        mega65_fb.done()
        txt.cls()
        for i in 0 to n-1 {
            if log[i] == 255
                txt.nl()
            else {
                txt.print_ub(log[i])
                txt.spc()
            }
        }
        if TIMES {
            txt.print_ub(sprites)
            txt.spc()
            txt.print_ub(boxes)
            txt.spc()
            txt.print_ub(clears)
            txt.nl()
        }
    }
    const ubyte COLUMNS = 40
    const ubyte ROWS = 25
    const bool WAIT = false
    const bool TIMES = false
}
