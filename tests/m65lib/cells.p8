; mega65_tiles.cells: a map of tile numbers and flips as tools/p8m65assets.py writes it.
%import textio
%import mega65_tiles
%zeropage basicsafe

main {
    uword[] @nosplit map = [0, 1, $4002, $8001, $c003, 300]
    uword[6] got
    ubyte[6] flips

    sub start() {
        ubyte i
        mega65_tiles.init(40, 25)
        mega65_tiles.cells(3, 2, &map, 3, 2)
        for i in 0 to 5 {
            got[i] = mega65_tiles.cell_get(3 + i % 3, 2 + i / 3)
            ; (the flips are the first byte of the cell's half in the colour RAM)
            mega65_dma.copy(mega65_tiles.COLOR_ADDRESS + ((2 + i / 3) * 40 + 3 + i % 3) * $0002, &flips as long + i, 1)
        }
        mega65_tiles.done()
        txt.cls()
        for i in 0 to 5 {
            txt.print_uw(got[i])
            txt.spc()
            txt.print_ubhex(flips[i], false)
            txt.spc()
        }
        txt.nl()
    }
}
