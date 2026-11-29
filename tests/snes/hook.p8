%import textio
%zeropage basicsafe

; A routine of the program's in the vertical blank (snes.on_vblank): it is called once
; in a blank, writes to the picture chip's memory, and is not called after it was
; taken out again.
main {
    ubyte calls

    asmsub blank() {
        %asm {{
            inc  p8v_calls
            lda  #$80
            sta  $2115
            lda  #<snes.VRAM_MAP1+5
            sta  $2116
            lda  #>snes.VRAM_MAP1+5
            sta  $2117
            lda  p8v_calls
            sta  $2118
            lda  #$08
            sta  $2119
            rts
        }}
    }

    sub start() {
        ubyte before
        ubyte now
        uword spin
        ubyte seen
        snes.on_vblank(&blank)
        sys.waitvsync()
        before = calls
        sys.wait(20)
        now = calls
        txt.print_ub(now - before)
        txt.nl()
        before = calls
        ubyte f0 = snes.frames_lo
        for spin in 0 to 20000 {
            seen++
        }
        now = calls
        ubyte f1 = snes.frames_lo
        txt.print_bool(now - before == f1 - f0)
        txt.spc()
        txt.print_bool(now - before >= 2)
        txt.nl()
        snes.on_vblank(0)
        sys.waitvsync()
        before = calls
        sys.wait(5)
        txt.print_ub(calls - before)
        txt.spc()
        snes.screen_off()
        txt.print_bool(snes.vram_read(snes.VRAM_MAP1 + 5) == mkword(8, calls))
        snes.screen_on()
        txt.nl()
    }
}
