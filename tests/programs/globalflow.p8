%import textio
%zeropage basicsafe

; Block variables whose first value needs a decision when the program starts: an if
; expression (with a constant condition and with one that is not), "or" and "and" that stop early, a call, and plain ones in between, so
; that the order of the values is seen.  (p8p8 crashed on the first of these.)
main {
    const bool BIG = true
    uword zero                                              ; (0 at the start)
    uword first = other.seed + 1
    uword picked = if other.seed > 5 $0500 else $0400
    uword second = first * 2
    uword sized = if BIG other.seed * $0064 else $0400
    bool either = other.seed == 7 or other.count() > 100
    bool both = other.seed == 7 and other.count() > 100
    ubyte chosen = if either other.count() else 99
    uword third = second + picked

    sub start() {
        txt.print_uw(first)
        txt.spc()
        txt.print_uwhex(picked, true)
        txt.spc()
        txt.print_uw(second)
        txt.spc()
        txt.print_uw(sized)
        txt.spc()
        txt.print_bool(either)
        txt.print_bool(both)
        txt.spc()
        txt.print_ub(chosen)
        txt.spc()
        txt.print_uw(third)
        txt.nl()
    }
}

other {
    ubyte seed = 7
    ; (it uses no variable: a block's variables may get their first values after
    ; another block's are worked out, which is not the same in every compiler)
    sub count() -> ubyte {
        return 12
    }
}
