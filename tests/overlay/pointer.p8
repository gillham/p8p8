%import textio
%zeropage basicsafe

; A call through a pointer from code that is in an overlay (make overlaycheck): to a
; subroutine in main memory, to one in the same overlay and to one in another.  The
; pointer is an argument of the way out of the overlay, in the scratch pointer.
%overlay 1, main.each, work.near
%overlay 2, work.far

main {
    sub start() {
        txt.print("pointer ")
        txt.print_uw(each(&work.plain, 1))
        txt.spc()
        txt.print_uw(each(&work.near, 2))
        txt.spc()
        txt.print_uw(each(&work.far, 3))
        txt.nl()
    }

    sub each(uword routine, ubyte v) -> uword {
        cx16.r0L = v
        void call(routine)
        return cx16.r1
    }
}

work {
    sub plain() {
        cx16.r1 = cx16.r0L as uword * 100 + 7
    }

    sub near() {
        cx16.r1 = cx16.r0L as uword * 100 + 8
    }

    sub far() {
        cx16.r1 = cx16.r0L as uword * 100 + 9
    }
}
