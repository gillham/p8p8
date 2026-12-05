; Tiles of the host library (host_tiles): two layers over a backdrop, tiles of one bit and
; of a byte a pixel, a cell's colour, the font, a palette entry changed afterwards.
; tests/hostsdk.sh runs it without a display and compares the picture it saves; with an
; argument the window stays, a ship moves with pad 0, until the escape key or START; that
; is also what tests/hostsdk.sh runs by a script (P8P8_HOST_SCRIPT).
%import host
%import host_tiles
%import host_input

main {
    ; a grid line down the left and along the top of a cell; a ship; a ball
    ubyte[] shapes = [
        %11111111, %10000000, %10000000, %10000000, %10000000, %10000000, %10000000, %10000000,
        %00011000, %00011000, %00111100, %00111100, %01111110, %11111111, %11011011, %10000001,
        %00111100, %01111110, %11111111, %11111111, %11111111, %11111111, %01111110, %00111100
    ]
    ; a tile of fixed colours with a middle in the cell's colour (255) and holes (0)
    ubyte[64] gem
    ubyte[] colors = [$20, $20, $30, $40, $60, $ff, $60, $20]
    ; (where the ship is: variables of the block, which a test's script can watch and change)
    ubyte ship_x
    ubyte ship_y

    sub start() {
        ubyte x
        ubyte y
        host.title("tiles")
        host_tiles.init(40, 30)
        host.load_palette(16, 2, &colors)
        for y in 0 to 7 {
            for x in 0 to 7 {
                if x == 0 or y == 0 or x == 7 or y == 7
                    gem[y * 8 + x] = 17
                else if (x + y) & 3 == 0
                    gem[y * 8 + x] = 0
                else
                    gem[y * 8 + x] = 255
            }
        }
        host_tiles.load_1bpp(1, &shapes, 3)
        host_tiles.load(4, &gem, 1)
        host_tiles.backdrop(1)
        ; the grid behind, in palette entry 16
        host_tiles.fill(0, 2, 4, 36, 22, 1, 16)
        ; things in front: the grid shows through where they have nothing
        for x in 0 to 15
            host_tiles.put(1, 4 + x * 2, 6, 2, x)
        for x in 0 to 15
            host_tiles.put(1, 4 + x * 2, 9, 3, 15 - x)
        for x in 0 to 7
            host_tiles.put(1, 6 + x * 3, 13, 4, 8 + x)
        host_tiles.text(1, 2, 1, 15, "host_tiles: 40 by 30 cells")
        host_tiles.text(1, 2, 2, 14, "tile at 6,13: ")
        host_tiles.put(1, 16, 2, host_tiles.font_first + '0' + lsb(host_tiles.get(1, 6, 13)), 10)
        host_tiles.text(0, 4, 20, 12, "on the layer behind")
        host_tiles.put(1, 6, 20, 3, 11)
        ; off and on again: nothing is lost
        host_tiles.visible(false)
        host_tiles.put(1, 30, 20, 2, 13)
        host_tiles.visible(true)
        ; a colour changed after the drawing: the grid
        host.set_palette(16, $404080)
        if not host.save_bmp("tiles.bmp")
            sys.exit(2)
        if sys.argc() > 1 {
            ship_x = 20
            ship_y = 25
            repeat {
                host_input.update()
                host_tiles.put(1, ship_x, ship_y, 0, 0)
                if host_input.pads[0] & host_input.LEFT != 0 and ship_x > 2
                    ship_x--
                if host_input.pads[0] & host_input.RIGHT != 0 and ship_x < 37
                    ship_x++
                if host_input.pads[0] & host_input.UP != 0 and ship_y > 4
                    ship_y--
                if host_input.pads[0] & host_input.DOWN != 0 and ship_y < 25
                    ship_y++
                host_tiles.put(1, ship_x, ship_y, 2, 14)
                if host_input.pressed[0] & (host_input.START | host_input.SELECT) != 0
                    break
                host.wait_frame()
            }
        }
    }
}
