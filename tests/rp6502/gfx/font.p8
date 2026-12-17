%import textio
%import rp6502_vga
%import rp6502_xram
%zeropage basicsafe

; Characters with a font and a palette of the program's own (make rp6502cmp: the
; picture's check sum).  The font is in XRAM by rows (font_glyph); a BPP4 cell's colour
; byte has the background in its high half; a colour of 0 lets the plane below through,
; and color(0, 0, 0) is a black that covers it.
main {
    const uword CELLS = $1000
    const uword FONT = $2000
    const uword PALETTE = $2800
    const uword TOP_CONFIG = $ff00
    const uword BACK_CELLS = $3000
    const uword BACK_CONFIG = $ff20
    ubyte[] arrow = [%00011000, %00111100, %01111110, %11111111, %00011000, %00011000, %00011000, %00011000]
    ubyte[] box =   [%11111111, %10000001, %10000001, %10000001, %10000001, %10000001, %10000001, %11111111]
    ubyte[] solid = [255, 255, 255, 255, 255, 255, 255, 255]
    ubyte[] blank = [0, 0, 0, 0, 0, 0, 0, 0]

    sub start() {
        void rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)
        rp6502_xram.fill(FONT, 0, 2048)
        rp6502_vga.font_glyph(FONT, 0, &blank, 8)
        rp6502_vga.font_glyph(FONT, 1, &arrow, 8)
        rp6502_vga.font_glyph(FONT, 2, &box, 8)
        rp6502_vga.font_glyph(FONT, 3, &solid, 8)
        rp6502_vga.palette_set(PALETTE, 0, 0)                               ; lets the back through
        rp6502_vga.palette_set(PALETTE, 1, rp6502_vga.color(0, 0, 0))       ; black that covers
        rp6502_vga.palette_set(PALETTE, 2, rp6502_vga.color(255, 64, 64))
        rp6502_vga.palette_set(PALETTE, 3, rp6502_vga.color(64, 255, 64))
        rp6502_vga.palette_set(PALETTE, 4, rp6502_vga.color(255, 255, 255))

        ; the back: a grid of boxes, green on covering black, on plane 0
        uword at
        for at in 0 to 40 * 30 - 1 {
            rp6502_xram.poke8(BACK_CELLS + at * 2, 2)
            rp6502_xram.poke8(BACK_CELLS + at * 2 + 1, $13)
        }
        rp6502_vga.chars_config(BACK_CONFIG, 40, 30, BACK_CELLS, PALETTE, FONT)
        void rp6502_vga.chars(rp6502_vga.BPP4, BACK_CONFIG, 0, 0, 0)

        ; the top: all cells empty and of colour 0, so the grid shows
        for at in 0 to 40 * 30 - 1 {
            rp6502_xram.poke8(CELLS + at * 2, 0)
            rp6502_xram.poke8(CELLS + at * 2 + 1, $00)
        }
        ubyte i
        for i in 0 to 9 {
            cell(5 + i, 4, 1, $02)       ; red arrows, the grid behind them
            cell(5 + i, 6, 1, $12)       ; red arrows on covering black
            cell(5 + i, 8, 1, $24)       ; white arrows on red
            cell(5 + i, 10, 3, $01)      ; cells of covering black
            cell(5 + i, 12, 3, $00)      ; cells of colour 0: nothing to see
        }
        rp6502_vga.chars_config(TOP_CONFIG, 40, 30, CELLS, PALETTE, FONT)
        void rp6502_vga.chars(rp6502_vga.BPP4, TOP_CONFIG, 1, 0, 0)
        repeat {
        }
    }

    sub cell(ubyte column, ubyte row, ubyte glyph, ubyte colours) {
        uword at = CELLS + (row as uword * 40 + column) * 2
        rp6502_xram.poke8(at, glyph)
        rp6502_xram.poke8(at + 1, colours)
    }
}
