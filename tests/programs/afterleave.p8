%import textio
%zeropage basicsafe

; What follows a statement that always leaves (a return, a break, a continue, or an if
; with a constant condition that has one): it is never run, and p8p8 does not write it.
; What can be reached another way stays: a label behind the return that a goto goes to,
; a subroutine that is defined there, a variable that is declared there and used by it.
; Compared with upstream by make vmcmp, make nativecmp and the emulator suites.
main {
    const bool FAST = true
    const bool SLOW = false
    uword calls

    sub quick(ubyte v) -> ubyte {
        calls++
        return v + 1
    }

    ; the feature switch: all of the rest is the other build's
    sub picked(ubyte v) -> ubyte {
        if FAST
            return quick(v)
        ubyte k
        for k in 0 to v
            calls += 100
        return 99
    }

    ; the switch the other way: the first part goes
    sub other(ubyte v) -> ubyte {
        if SLOW
            return 77
        else
            v += 2
        return v * 2
    }

    ; a label behind a return is still a place to go to
    sub labelled(ubyte v) -> ubyte {
        if v == 0
            goto later
        return 1
later:
        return 2
    }

    ; a subroutine and its variable that are written behind the return
    sub outer(ubyte v) -> ubyte {
        kept = v
        return inner() + 1
        ubyte kept
        sub inner() -> ubyte {
            return kept * 3
        }
    }

    ; in a loop: what is behind a break or a continue
    sub looped() -> ubyte {
        ubyte total = 0
        ubyte i
        for i in 1 to 10 {
            if i == 4 {
                continue
                total += 100
            }
            if i == 8 {
                if FAST
                    break
                total += 50
            }
            total += i
        }
        return total
    }

    sub start() {
        txt.print_ub(picked(5))
        txt.spc()
        txt.print_ub(other(5))
        txt.spc()
        txt.print_ub(labelled(0))
        txt.print_ub(labelled(1))
        txt.spc()
        txt.print_ub(outer(4))
        txt.spc()
        txt.print_ub(looped())
        txt.spc()
        txt.print_uw(calls)
        txt.nl()
    }
}
