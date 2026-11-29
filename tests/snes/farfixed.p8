%import textio
%import farmem
%zeropage basicsafe

; far memory at addresses that are constants, in a program that is ROM: the check
; for writes into the program has to let these through
main {
    &ubyte[2000] map = $7f0000
    const long SCRATCH = $7f1000

    sub start() {
        map[5] = 3
        @(SCRATCH + 1) = map[5]
        @(SCRATCH + 1) += 4
        pokew(SCRATCH + 2, 12345)
        txt.print_ub(@(SCRATCH + 1))
        txt.spc()
        txt.print_uw(peekw(SCRATCH + 2))
        txt.spc()
        txt.print_ub(map[5])
        txt.nl()
        ; the address of a far variable as an argument: a long, with its bank
        @(SCRATCH + 1100) = 1
        farmem.fill(&map, 2000, 9)
        farmem.copy(&map, SCRATCH + 100, 1000)
        txt.print_ub(map[1999])
        txt.spc()
        txt.print_ub(@(SCRATCH + 1099))
        txt.spc()
        txt.print_ub(@(SCRATCH + 1100))
        txt.nl()
    }
}
