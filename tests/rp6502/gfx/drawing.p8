%import graphics
%zeropage basicsafe

; The library's graphics module on the Picocomputer 6502 (make rp6502cmp): lines in
; every direction, rectangles, circles and discs that go over the picture's edges,
; rows that begin and end on odd pixels, single pixels.  The picture after 60 frames
; is compared by its check sum (drawing.crc); it was looked at when that was written.
main {
    sub start() {
        graphics.enable_bitmap_mode()
        graphics.clear_screen(15, 4)
        graphics.rect(0, 0, 320, 240)
        ubyte k
        for k in 0 to 11 {
            graphics.colors(k + 1, 0)
            graphics.line(160, 120, 20 + k * 25 as uword, 10)
            graphics.line(160, 120, 20 + k * 25 as uword, 229)
        }
        graphics.colors(11, 0)
        graphics.line(160, 120, 5, 120)
        graphics.line(160, 120, 314, 120)
        graphics.colors(0, 0)
        graphics.fillrect(21, 91, 59, 37)
        graphics.colors(14, 0)
        graphics.rect(20, 90, 61, 39)
        graphics.horizontal_line(23, 95, 1)
        graphics.horizontal_line(23, 97, 2)
        graphics.horizontal_line(24, 99, 2)
        graphics.horizontal_line(23, 101, 7)
        graphics.horizontal_line(24, 103, 7)
        for k in 0 to 9
            graphics.plot(30 + k * 3 as uword, 110 + (k & 1) as uword)
        graphics.colors(9, 0)
        graphics.disc(250, 110, 30)
        graphics.colors(15, 0)
        graphics.circle(250, 110, 34)
        graphics.circle(250, 110, 1)
        graphics.colors(10, 0)
        graphics.disc(310, 230, 25)
        graphics.circle(5, 235, 20)
        graphics.horizontal_line(300, 60, 100)
        graphics.plot(400, 10)
        repeat {
            sys.waitvsync()
        }
    }
}
