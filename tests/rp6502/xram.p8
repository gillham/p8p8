%import textio
%import rp6502_xram
%zeropage basicsafe

; The Picocomputer 6502's extended memory (make rp6502cmp): bytes and words through
; the portal, blocks both ways, a fill, a file straight into XRAM and back out of it,
; and an extended register that a device takes and one that it refuses.  What it must
; print is xram.out.
main {
    uword source = memory("source", 300, 1)
    uword back = memory("back", 300, 1)

    sub start() {
        rp6502_xram.poke8($1234, 77)
        rp6502_xram.poke16($2000, $beef)
        txt.print_ub(rp6502_xram.peek8($1234))
        txt.spc()
        txt.print_uwhex(rp6502_xram.peek16($2000), true)
        txt.spc()
        txt.print_ubhex(rp6502_xram.peek8($2001), true)
        txt.nl()

        uword i
        for i in 0 to 299
            source[i] = lsb(i * 3 + 1)
        rp6502_xram.fill($8000, $55, 1000)
        rp6502_xram.write($8100, source, 300)
        rp6502_xram.read(back, $8100, 300)
        uword wrong = 0
        for i in 0 to 299 {
            if back[i] != source[i]
                wrong++
        }
        txt.print_uw(wrong)
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($80ff))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($8100 + 300))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($8000 + 999))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($8000 + 1000) ^ rp6502_xram.peek8($8000 + 1000))
        txt.nl()

        txt.print_bool(rp6502_xram.save("rptest-xram.bin", $8100, 300))
        rp6502_xram.fill($9000, 0, 400)
        txt.spc()
        txt.print_uw(rp6502_xram.load("rptest-xram.bin", $9000))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($9000))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($9000 + 299))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($9000 + 300))
        txt.spc()
        txt.print_uw(rp6502_xram.load("rptest-none.bin", $9000))
        diskio.delete("rptest-xram.bin")
        txt.nl()

        ; the keyboard's state mapped at $ff00 in XRAM (device 0, channel 0, register 0),
        ; and a canvas that the video does not have (device 1, channel 0, register 0)
        txt.print_bool(rp6502_xram.xreg1(0, 0, 0, $ff00))
        txt.spc()
        txt.print_bool(rp6502_xram.xreg1(1, 0, 0, 99))
        txt.nl()
    }
}
