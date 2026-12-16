%import textio
%import rp6502_xram
%zeropage basicsafe

; The Picocomputer 6502's extended memory as far memory (make rp6502cmp): addresses
; from $10000 on are XRAM, which the generated code reaches through the RIA's portal.
; Bytes, words and longs at fixed addresses and at computed ones, arrays there, and
; arithmetic in place; the same bytes are then read through the library's routines.
; What it must print is farxram.out.
main {
    &ubyte counter = $10010
    &uword total = $10020
    &long big = $10030
    &ubyte[8] table = $10040

    sub start() {
        counter = 200
        counter += 60
        total = 1000
        total += counter
        total *= 3
        big = 100000
        big += total
        txt.print_ub(counter)
        txt.spc()
        txt.print_uw(total)
        txt.spc()
        txt.print_l(big)
        txt.nl()

        ubyte i
        for i in 0 to 7
            table[i] = i * 11
        ubyte sum = 0
        for i in 0 to 7
            sum += table[i]
        table[3]++
        txt.print_ub(sum)
        txt.spc()
        txt.print_ub(table[3])
        txt.spc()
        txt.print_ub(table[7])
        txt.nl()

        @($10100) = 42
        pokew($10102, $beef)
        long base = $10200
        @(base + 5) = 77
        base[6] = 78
        txt.print_ub(@($10100))
        txt.spc()
        txt.print_uwhex(peekw($10102), true)
        txt.spc()
        txt.print_ub(peek(base + 5) + @(base + 6))
        txt.nl()

        ; the same memory by the library's routines (XRAM's own addresses, from 0)
        txt.print_ub(rp6502_xram.peek8($0010))
        txt.spc()
        txt.print_uw(rp6502_xram.peek16($0020))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($0043))
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($0100))
        txt.spc()
        txt.print_ubhex(rp6502_xram.peek8($0103), true)
        txt.spc()
        txt.print_ub(rp6502_xram.peek8($0205))
        txt.nl()
    }
}
