; mega65_machine (model, attic RAM, the ROM's version), sprite collisions, fades and colour cycling.
%import textio
%import mega65_machine
%import mega65_sprites
%import mega65_palette
%import mega65_dma
%zeropage basicsafe

main {
    ubyte[64] block
    ubyte[] colours = [255, 128, 0,   0, 64, 255,   16, 32, 48,   200, 100, 50]
    ubyte[3] attic

    sub rgb(ubyte n) {
        ; a colour as the chip has it, the halves of each byte put right again
        ubyte part
        for part in 0 to 2 {
            ubyte v = @($d100 + part * $0100 + n)
            txt.print_ub((v << 4) | (v >> 4))
            txt.spc()
        }
    }

    sub start() {
        ubyte i
        ; ---- collisions: three full blocks, 0 and 1 on each other, 2 alone; then apart
        txt.cls()
        for i in 0 to 63
            block[i] = 255
        mega65_dma.copy(&block as long, $41000, 64)
        mega65_sprites.init()
        for i in 0 to 2 {
            mega65_sprites.image(i, $41000)
            mega65_sprites.show(i)
        }
        mega65_sprites.move(0, 100, 150)
        mega65_sprites.move(1, 110, 155)
        mega65_sprites.move(2, 250, 200)
        mega65.wait_frames(2)
        mega65_sprites.check()
        mega65.wait_frames(3)
        mega65_sprites.check()
        ubyte[14] seen
        seen[0] = mega65_sprites.hit_sprites
        seen[1] = mega65_sprites.hit_backgrounds
        seen[2] = mega65_sprites.touching(0, 1) as ubyte
        seen[3] = mega65_sprites.touching(0, 2) as ubyte
        seen[4] = mega65_sprites.hit(2) as ubyte
        seen[5] = mega65_sprites.overlap(0, 1) as ubyte
        seen[6] = mega65_sprites.overlap(1, 2) as ubyte
        ; a character under sprite 2
        txt.plot(lsb((250 - 24 + 8) / (if txt.width() == 80 4 else 8)), 20)
        txt.chrout('*')
        mega65_sprites.move(1, 400, 155)
        mega65.wait_frames(2)
        mega65_sprites.check()
        mega65.wait_frames(3)
        mega65_sprites.check()
        seen[7] = mega65_sprites.hit_sprites
        seen[8] = mega65_sprites.hit_background(2) as ubyte
        seen[9] = mega65_sprites.hit_background(0) as ubyte
        seen[10] = mega65_sprites.overlap(0, 1) as ubyte
        ; sizes: 16 colours and 16 wide, 30 rows, twice as wide
        mega65_sprites.format(1, true, true, true)
        mega65_sprites.height(30)
        c64.XXPAND = 2
        seen[11] = lsb(mega65_sprites.width(1))
        seen[12] = lsb(mega65_sprites.tall(1))
        seen[13] = lsb(mega65_sprites.left(1) - 400) + lsb(mega65_sprites.top(1))
        mega65_sprites.init()
        txt.cls()
        for i in 0 to 13 {
            txt.print_ub(seen[i])
            txt.spc()
        }
        txt.nl()

        ; ---- the machine
        txt.print_bool(mega65.model() == mega65.MODEL_R3)      ; Xemu's
        txt.spc()
        ; what is in the attic RAM stays as it was
        attic[0] = 11
        attic[1] = 22
        mega65_dma.copy(&attic as long, $8000000, 1)
        mega65_dma.copy(&attic as long + 1, $8700000, 1)
        txt.print_ub(mega65.attic_megabytes())
        txt.spc()
        txt.print_bool(mega65.has_attic())
        txt.spc()
        mega65_dma.copy($8000000, &attic as long + 2, 1)
        txt.print_ub(attic[2])
        txt.spc()
        mega65_dma.copy($8700000, &attic as long + 2, 1)
        txt.print_ub(attic[2])
        txt.spc()
        txt.print_bool(mega65.rom_version() > 920000)
        txt.nl()

        ; ---- fades: colours 32 to 35 from black in 8 frames, and out again
        mega65_palette.fade_in(32, 4, &colours, 8)
        rgb(32)
        txt.print_bool(mega65_palette.fading())
        txt.spc()
        repeat 4
            void mega65_palette.fade_step()
        rgb(32)                                         ; half
        ubyte steps = 4
        while mega65_palette.fade_step()
            steps++
        txt.print_ub(steps)                             ; the eighth call said false
        txt.spc()
        rgb(32)
        rgb(35)
        txt.nl()
        mega65_palette.fade_out(32, 4, &colours, 3)
        rgb(33)
        void mega65_palette.fade_step()
        rgb(33)
        void mega65_palette.fade_step()
        txt.print_bool(mega65_palette.fade_step())
        txt.spc()
        rgb(33)
        txt.print_bool(mega65_palette.fade_step())
        txt.nl()
        ; ---- cycling: 32 to 35 up, then down twice
        mega65_palette.load(32, 4, &colours)
        mega65_palette.cycle(32, 4, true)
        rgb(32)
        rgb(33)
        mega65_palette.cycle(32, 4, false)
        mega65_palette.cycle(32, 4, false)
        rgb(32)
        rgb(35)
        txt.nl()
    }
}
