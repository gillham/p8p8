; mega65_fb: sprites, boxes and pixels over every edge of the picture, and text and numbers in the ROM's font.
%import textio
%import mega65_fb
%import mega65_palette
%zeropage basicsafe

main {
    ubyte[] colours = [255, 255, 0,   32, 64, 192,   255, 48, 48,   0, 160, 0,   255, 255, 255]
    ubyte[80] log
    ubyte n
    ubyte[64] tile

    sub put(ubyte v) {
        log[n] = v
        n++
    }

    sub start() {
        ubyte i
        mega65_palette.load(32, 5, &colours)
        c64.EXTCOL = 0
        c64.BGCOL0 = 0
        for i in 0 to 63
            tile[i] = 33 + (i & 1)
        mega65_fb.init(40, 25)
        mega65_fb.clear(0)
        mega65_fb.sheet(&tile as long, 8)
        ; over every edge: only the part inside is drawn, and nothing lands elsewhere
        mega65_fb.sprite(-3, -2, 8, 8, 0, 0)
        mega65_fb.sprite(316, 196, 8, 8, 0, 0)
        mega65_fb.sprite(-8, 50, 8, 8, 0, 0)
        mega65_fb.sprite(320, 50, 8, 8, 0, 0)
        mega65_fb.sprite(100, -20, 8, 8, 0, 0)
        mega65_fb.box(-10, 100, 20, 4, 32)
        mega65_fb.box(310, 190, 50, 50, 35)
        mega65_fb.box(50, -5, 4, 10, 36)
        mega65_fb.pixel(-1, 5, 36)
        mega65_fb.pixel(5, 200, 36)
        put(mega65_fb.pixel_get(0, 0))      ; the sprite's pixel 3, 2
        put(mega65_fb.pixel_get(4, 5))
        put(mega65_fb.pixel_get(5, 5))
        put(mega65_fb.pixel_get(4, 6))
        put(mega65_fb.pixel_get(316, 196))
        put(mega65_fb.pixel_get(319, 199))
        put(mega65_fb.pixel_get(315, 196))
        put(mega65_fb.pixel_get(0, 50))
        put(mega65_fb.pixel_get(319, 50))
        put(mega65_fb.pixel_get(100, 0))
        put(mega65_fb.pixel_get(0, 100))
        put(mega65_fb.pixel_get(9, 103))
        put(mega65_fb.pixel_get(10, 103))
        put(mega65_fb.pixel_get(310, 190))
        put(mega65_fb.pixel_get(319, 199 - 1))
        put(mega65_fb.pixel_get(309, 190))
        put(mega65_fb.pixel_get(50, 0))
        put(mega65_fb.pixel_get(53, 4))
        put(mega65_fb.pixel_get(53, 5))
        put(mega65_fb.pixel_get(0, 5))
        put(255)
        ; text: an A is  ...XX... / ..XXXX.. / .XX..XX. / .XXXXXX. ...
        mega65_fb.transparent(77)
        mega65_fb.char(20, 20, sc:'a', 36)
        put(mega65_fb.pixel_get(23, 20))
        put(mega65_fb.pixel_get(22, 20))
        put(mega65_fb.pixel_get(21, 23))
        put(mega65_fb.pixel_get(20, 23))
        put(mega65_fb.pixel_get(23, 22))
        mega65_fb.print(40, 40, "Score", 32)
        mega65_fb.text(40, 50, sc:"lives", 34)
        mega65_fb.number(88, 40, 1234, 6, sc:'0', 36, 33)
        mega65_fb.number(88, 50, 7, 3, sc:' ', 36, 0)
        mega65_fb.number(88, 60, 0, 3, sc:' ', 36, 0)
        mega65_fb.number(120, 60, 65535, 5, sc:'0', 36, 0)
        put(mega65_fb.pixel_get(88, 40))            ; the box behind
        put(mega65_fb.pixel_get(88 + 47, 47))
        put(mega65_fb.pixel_get(88 + 48, 47))
        ; the game's sheet and transparent value are as they were
        put(mega65_fb.leave_value)
        put(lsb(mega65_fb.sheet_stride))
        put(255)
        mega65_fb.flip_pages()
        if WAIT {
            repeat {
            }
        }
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
    }
    const bool WAIT = false
}
