; a value compared with a number that does not fit its type: the comparison is one of
; the wider type (a ubyte against 345 is never greater; cut to a byte it was compared
; with 89)
%import textio
%zeropage basicsafe

main {
    const uword MAXIMUM = 352
    const ubyte HEADER = 7
    ubyte[8] rec

    sub show(bool b) {
        if b
            txt.chrout('1')
        else
            txt.chrout('0')
    }

    sub start() {
        rec[5] = 183
        ubyte @shared ub = 183
        byte @shared sb = -3
        uword @shared uw = 40000
        word @shared sw = -2

        ; as values
        show(rec[5] > MAXIMUM - HEADER)
        show(rec[5] > 345)
        show(ub > 345)
        show(ub > MAXIMUM)
        show(ub >= 439)
        show(ub < 345)
        show(ub <= MAXIMUM - HEADER)
        show(ub == 439)
        show(ub != 439)
        show(345 < ub)
        show(345 > ub)
        show(439 == ub)
        txt.nl()
        show(sb == -259)
        txt.nl()
        show(uw > 70000)
        show(uw < 70000)
        show(uw == 105536)
        txt.nl()

        ; as conditions
        if rec[5] == 0 or rec[5] > MAXIMUM - HEADER
            txt.print("wrong ")
        else
            txt.print("right ")
        if ub < 256 and ub != 439
            txt.print("right ")
        else
            txt.print("wrong ")
        ubyte n = 0
        while ub < 300 and n < 3 {
            n++
        }
        txt.print_ub(n)
        txt.spc()
        txt.print_ub(if ub > 300 1 else 2)
        txt.nl()
    }
}
