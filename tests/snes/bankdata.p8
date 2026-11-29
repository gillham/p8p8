%import textio
%import farmem
%zeropage basicsafe

; Data in another bank of the cartridge: a block with %overlay that holds bytes in
; assembly (and could hold a file, with %asmbinary).  The main program gets it into
; the picture chip's memory by DMA (snes.source_bank), reads it by a far address, and
; copies it into RAM.
main {
    ubyte[16] copy

    sub start() {
        ; to the picture chip, straight from bank 3
        snes.screen_off()
        snes.source_bank = 3
        snes.vram_copy(snes.VRAM_TILES + 16, &pictures.tile, 32)
        snes.palette(50, &pictures.colours, 2)
        snes.source_bank = 0
        snes.CGADD = 50
        ubyte first = @($213b)
        txt.print_uwhex(mkword(@($213b) & $7f, first), false)
        txt.spc()
        txt.print_uwhex(snes.vram_read(snes.VRAM_TILES + 16), false)
        txt.spc()
        txt.print_uwhex(snes.vram_read(snes.VRAM_TILES + 16 + 15), false)
        snes.screen_on()
        txt.nl()
        ; through the draw queue
        snes.source_bank = 3
        snes.queue_palette(40, &pictures.colours, 2)
        snes.source_bank = 0
        snes.await_draw_queue()
        sys.waitvsync()
        snes.screen_off()
        snes.CGADD = 41
        ubyte low = @($213b)
        txt.print_uwhex(mkword(@($213b) & $7f, low), false)
        snes.screen_on()
        txt.nl()
        ; by a far address, and into RAM
        long where = mklong2(3, &pictures.tile)
        txt.print_ubhex(@(where + 2), false)
        txt.spc()
        farmem.copy(where, &copy, 16)
        txt.print_ubhex(copy[4], false)
        txt.spc()
        txt.print_ub(pictures.count())
        txt.nl()
    }
}

pictures {
    %overlay 3
    %option force_output

    sub count() -> ubyte {
        return 2
    }

    tile:
    %asm {{
        .byte  $11, $22, $33, $44, $55, $66, $77, $88, $99, $aa, $bb, $cc, $dd, $ee, $ff, $00
        .byte  $01, $02, $03, $04, $05, $06, $07, $08, $09, $0a, $0b, $0c, $0d, $0e, $0f, $10
    }}
    colours:
    %asm {{
        .word  $1234, $2345
    }}
}
