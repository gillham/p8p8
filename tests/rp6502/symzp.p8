; The names of a Picocomputer program in name.sym: the variables in the zero page
; are there with the others (the Makefile's test).
%import textio
%zeropage kernalsafe
main {
    ubyte @requirezp counter
    uword @requirezp pointer1
    ubyte[4] table
    uword plain
    sub start() {
        ubyte @zp local
        for local in 0 to 3 {
            table[local] = local
            counter++
            pointer1 += plain
        }
        txt.print_ub(counter)
    }
}
