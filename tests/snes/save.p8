%import textio
%zeropage basicsafe

; The cartridge's RAM for saved games is memory that can be written and read.
main {
    sub start() {
        ubyte i
        for i in 0 to 15
            snes.save[i] = i * 3
        snes.save[255] = 77
        @(snes.SAVE_RAM + 2047) = 99
        txt.print_ub(snes.save[5])
        txt.spc()
        txt.print_ub(snes.save[255])
        txt.spc()
        txt.print_ub(@(snes.SAVE_RAM + 2047))
        txt.nl()
    }
}
