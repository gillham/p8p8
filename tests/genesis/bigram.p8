%import textio

; A program with more variables than the RAM's upper half holds: they are laid out
; from the RAM's start, and reached with long addresses.
main {
    ubyte[30000] big
    uword[1000] words

    sub start() {
        uword i
        for i in 0 to 29999
            big[i] = lsb(i)
        for i in 0 to 999
            words[i] = i * 3
        txt.print_ub(big[29999])
        txt.spc()
        txt.print_uw(words[999])
        txt.spc()
        txt.print_bool(&big < $ff8000)
        txt.nl()
    }
}
