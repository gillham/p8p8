%import textio
%import genesissave

; The cartridge's RAM for saved games is memory that can be written and read, and the
; header says that it is there.
main {
    sub start() {
        uword i
        for i in 0 to 15
            genesissave.write(i, lsb(i) * 3)
        genesissave.write(genesissave.SIZE - 1, 99)
        txt.print_ub(genesissave.read(5))
        txt.spc()
        txt.print_ub(genesissave.read(genesissave.SIZE - 1))
        txt.spc()
        txt.chrout(@($1b0))
        txt.chrout(@($1b1))
        txt.nl()
    }
}
