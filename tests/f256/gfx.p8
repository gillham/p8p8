; The bitmap graphics of the F256 (the graphics module): what the registers hold, where
; the pixels go, and the picture's rows summed.  The same on f256 and on f256flat.
%import textio
%import graphics

main {
    ubyte[160] row

    sub start() {
        graphics.enable_bitmap_mode()
        txt.print("bitmap ")
        txt.print_bool(graphics.pixels != 0)
        txt.print(" shown ")
        txt.print_ubhex(f256_video.shown(), false)
        txt.nl()

        graphics.clear_screen(1, 6)
        graphics.plot(0, 0)
        graphics.plot(319, 239)
        graphics.plot(320, 10)                  ; outside
        graphics.plot(10, 240)
        txt.print_ub(graphics.pget(0, 0))
        txt.spc()
        txt.print_ub(graphics.pget(319, 239))
        txt.spc()
        txt.print_ub(graphics.pget(1, 0))
        txt.spc()
        txt.print_ub(graphics.pget(319, 238))
        txt.nl()

        graphics.colors(2, 6)
        graphics.horizontal_line(300, 50, 100)  ; cut at the edge
        graphics.vertical_line(5, 230, 20)
        graphics.rect(20, 20, 60, 40)
        graphics.colors(5, 6)
        graphics.fillrect(100, 100, 50, 30)
        graphics.colors(7, 6)
        graphics.line(0, 239, 319, 0)
        graphics.line(319, 120, 200, 130)
        graphics.colors(14, 6)
        graphics.circle(160, 120, 50)
        graphics.colors(200, 6)
        graphics.disc(260, 180, 30)
        graphics.disc(10, 10, 30)               ; partly outside

        txt.print("rows")
        sum(0)
        sum(20)
        sum(50)
        sum(110)
        sum(120)
        sum(180)
        sum(239)
        txt.nl()
        txt.print("all ")
        uword total = 0
        ubyte y
        for y in 0 to 239
            total += rowsum(y)
        txt.print_uw(total)
        txt.nl()
        graphics.disable_bitmap_mode()
        txt.print("shown ")
        txt.print_ubhex(f256_video.shown(), false)
        txt.nl()
    }

    sub sum(ubyte y) {
        txt.spc()
        txt.print_uw(rowsum(y))
    }

    ; a row's 320 bytes added up, in two halves
    sub rowsum(ubyte y) -> uword {
        uword total = 0
        ubyte i
        f256_pixels.take(&row, graphics.at(0, y), 160)
        for i in 0 to 159
            total += row[i]
        f256_pixels.take(&row, graphics.at(160, y), 160)
        for i in 0 to 159
            total += row[i]
        return total
    }
}
