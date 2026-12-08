%import textio
%zeropage basicsafe

; Which overlay has to be there after a call: the one whose code goes on running.  The
; main program calls two overlays in turn (nothing has to come back for it), and an
; overlay calls the main program, which calls the other overlay: then the first one has
; to be back when the main program returns into it.

main {
    uword total

    sub start() {
        ubyte i
        for i in 1 to 10 {
            total += first.one(i)
            total += second.two(i)
        }
        txt.print_uw(total)                 ; 55 + 110
        txt.spc()
        txt.print_uw(first.outer(5))        ; goes through main.middle into overlay 2
        txt.spc()
        txt.print_uw(second.deep(3))
        txt.spc()
        txt.print_uw(first.one(7))
        txt.nl()
    }

    ; code of the main program between two overlays
    sub middle(uword n) -> uword {
        return second.two(lsb(n)) + 1000
    }

    sub back(ubyte n) -> uword {
        return first.one(n) + 50
    }
}

first {
    %overlay 1

    sub one(ubyte n) -> uword {
        return n
    }

    sub outer(ubyte n) -> uword {
        uword got = main.middle(n)          ; overlay 2 runs in between
        return got + after(n)               ; this overlay's code again
    }

    sub after(ubyte n) -> uword {
        return (n as uword) * 100
    }
}

second {
    %overlay 2

    sub two(ubyte n) -> uword {
        return (n as uword) * 2
    }

    sub deep(ubyte n) -> uword {
        uword got = main.back(n)            ; the main program, then overlay 1, then here again
        return got + two(n)
    }
}
