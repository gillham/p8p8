; mega65_sprites: two sprites of 16 colours set up, and the picture chip's registers read back.
%import textio
%import mega65_sprites
%import mega65_palette
%import mega65_dma
%zeropage basicsafe

main {
    ubyte[128] ball             ; 16 by 16 in 16 colours: 8 bytes a row
    ubyte[] colours = [0, 0, 0,   255, 255, 255,   255, 64, 64,   64, 255, 64,   64, 64, 255]

    sub start() {
        ubyte i
        ; a frame of colour 1 around stripes of 2, 3 and 4; the corners transparent (0)
        for i in 0 to 127
            ball[i] = ((i / 8) % 3 + 2) * $11
        for i in 0 to 7 {
            ball[i] = $11
            ball[120 + i] = $11
        }
        for i in 0 to 15 {
            ball[i * 8] = (ball[i * 8] & $0f) | $10
            ball[i * 8 + 7] = (ball[i * 8 + 7] & $f0) | $01
        }
        ball[0] = $00
        ball[7] = $00
        ball[120] = $00
        ball[127] = $00
        mega65_dma.copy(&ball as long, $41000, 128)
        mega65_sprites.init()
        ; sprite 2 takes colours 32 to 47, sprite 3 48 to 63
        mega65_palette.load(32, 5, &colours)
        mega65_palette.load(48, 5, &colours)
        mega65_palette.set(49, 255, 255, 0)
        for i in 2 to 3 {
            mega65_sprites.format(i, true, true, true)
            mega65_sprites.image(i, $41000)
            mega65_sprites.colour(i, 0)
            mega65_sprites.show(i)
        }
        mega65_sprites.height(16)
        mega65_sprites.move(2, 100, 100)
        mega65_sprites.move(3, 300, 180)
        txt.print_uwhex(&mega65_sprites.pointers & 63, true)
        txt.spc()
        txt.print_uwhex(mega65_sprites.pointers[2], true)
        txt.spc()
        txt.print_ubhex(c64.SPENA, true)
        txt.print_ubhex(c64.MSIGX, true)
        txt.print_ubhex(mega65.SPR16EN, true)
        txt.print_ubhex(mega65.SPRX64EN, true)
        txt.print_ubhex(mega65.SPRHGTEN, true)
        txt.print_ubhex(@($d006), true)
        txt.print_ubhex(@($d007), true)
        txt.nl()
        mega65_sprites.hide(2)
        mega65_sprites.hide(3)
        txt.print_ubhex(c64.SPENA, true)
        txt.nl()
    }
}
