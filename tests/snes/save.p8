%import textio
%import snessave
%zeropage basicsafe

; The cartridge's RAM for saved games is memory that can be written and read.
main {
    sub start() {
        ubyte i
        for i in 0 to 15
            snessave.ram[i] = i * 3
        snessave.ram[255] = 77
        @(snessave.ADDRESS + 2047) = 99
        txt.print_ub(snessave.ram[5])
        txt.spc()
        txt.print_ub(snessave.ram[255])
        txt.spc()
        txt.print_ub(@(snessave.ADDRESS + 2047))
        txt.nl()
    }
}
