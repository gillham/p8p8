%import textio
%zeropage basicsafe

; A routine of the program's in the vertical blank (nes.on_vblank): it is called once
; in a blank, also while the program is busy, and not after it was taken out again.
main {
    ubyte calls
    ubyte seen

    asmsub blank() {
        %asm {{
            inc  p8v_calls
            rts
        }}
    }

    sub start() {
        ubyte before
        ubyte now
        uword spin
        nes.on_vblank(&blank)
        sys.waitvsync()
        before = calls
        sys.wait(20)
        now = calls
        txt.print_ub(now - before)
        txt.nl()
        ; a tick that is longer than a frame: the blanks go on
        before = calls
        ubyte f0 = nes.frames_lo
        for spin in 0 to 20000 {
            seen++
        }
        now = calls
        ubyte f1 = nes.frames_lo
        txt.print_bool(now - before == f1 - f0)
        txt.spc()
        txt.print_bool(now - before >= 3)
        txt.nl()
        nes.on_vblank(0)
        sys.waitvsync()
        before = calls
        sys.wait(5)
        txt.print_ub(calls - before)
        txt.nl()
        ; the page for saved games of the nesmmc1 cartridge is memory like any other
        ; (nes_py has RAM there for the plain cartridge too)
        nes.save[0] = 42
        nes.save[255] = 7
        txt.print_ub(nes.save[0] + nes.save[255])
        txt.nl()
    }
}
