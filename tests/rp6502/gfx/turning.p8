%import rp6502_vga
%zeropage basicsafe

; The Picocomputer 6502's sprites with transforms (make rp6502cmp): one picture of 32
; by 32 in 16 bits a pixel, an arrow with a transparent margin, shown as it is, turned
; by an eighth and a quarter of a turn, at twice the size, and at half the size turned
; round.  The picture after 60 frames is compared by its check sum (turning.crc); it
; was looked at when that was written.
main {
    const uword IMAGE = $0000           ; 32 * 32 * 2 bytes
    const uword ARRAY = $1000

    sub start() {
        void rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)
        ; a grey background of 1 bit a pixel, so that the sprites' squares show
        rp6502_xram.fill($2000, $ff, 40 * 240)
        rp6502_vga.palette_set($5000, 0, rp6502_vga.color(0, 0, 0))
        rp6502_vga.palette_set($5000, 1, rp6502_vga.color(60, 60, 60))
        rp6502_vga.bitmap_config($5010, 320, 240, $2000, $5000)
        void rp6502_vga.bitmap(rp6502_vga.BPP1, $5010, 0, 0, 0)

        ; the arrow: a shaft and a head pointing right, inside a margin of 8
        ubyte y
        for y in 0 to 31 {
            ubyte x
            for x in 0 to 31 {
                uword colour = 0
                if y >= 14 and y <= 17 and x >= 8 and x <= 18
                    colour = rp6502_vga.color(255, 255, 0)
                else if x >= 18 and x <= 24 {
                    ubyte spread = 24 - x
                    if y + spread >= 16 and y <= 16 + spread
                        colour = rp6502_vga.color(255, 80, 0)
                }
                if x == 8 and y == 8
                    colour = rp6502_vga.color(255, 255, 255)     ; (a mark in one corner)
                rp6502_xram.poke16(IMAGE + (y as uword * 32 + x) * $0002, colour)
            }
        }
        ubyte k
        for k in 0 to 4
            rp6502_vga.asprite(ARRAY, k, 20 + k * 58 as word, 100, IMAGE, 5)
        rp6502_vga.asprite_turn(ARRAY, 1, 5, 32, 256)       ; an eighth of a turn
        rp6502_vga.asprite_turn(ARRAY, 2, 5, 64, 256)       ; a quarter
        rp6502_vga.asprite_turn(ARRAY, 3, 5, 0, 128)        ; twice the size
        rp6502_vga.asprite_turn(ARRAY, 4, 5, 128, 512)      ; half the size, turned round
        rp6502_vga.asprite_move(ARRAY, 4, 252, 40)
        void rp6502_vga.sprites16(rp6502_vga.SPRITES16_AFFINE, ARRAY, 5, 0, 0, 0)
        repeat {
            sys.waitvsync()
        }
    }
}
