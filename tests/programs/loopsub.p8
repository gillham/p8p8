%import textio
%zeropage basicsafe

; A subroutine defined in the body of a while, a do-until or a repeat without a count
; is the enclosing subroutine's own (upstream makes labels and jumps of those loops
; first): it is called from inside the loop and from after it, and sees the variables
; that are declared in the loop's body.
main {
    sub start() {
        uword total = 0
        ubyte round = 0
        repeat {
            ubyte[4] seen
            round++
            if round > 3
                break
            note(round)
            while total < 5 {
                bump()

                sub bump() {
                    total += 2
                }
            }

            sub note(ubyte n) {
                seen[n] = n * 10
                total += seen[n]
                inner()

                sub inner() {
                    do {
                        deepest()

                        sub deepest() {
                            total++
                        }
                    } until total & 1 == 0
                }
            }
        }
        bump()
        note(1)
        txt.print_uw(total)
        txt.spc()
        txt.print_ub(round)
        txt.nl()
    }
}
