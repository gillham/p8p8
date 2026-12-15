%import textio
%import conv
%zeropage basicsafe

; Subroutines in an %overlay list that are not the program's own blocks' (make
; overlaycheck): a routine of the library in assembly, which names its block's other
; routines and its buffer without the block's name, and a private subroutine of
; another block, which the list places and does not call.
%overlay 1, conv.str_uw, tools.hidden
%overlay 2, conv.str_ubhex

main {
    sub start() {
        txt.print("libsub ")
        txt.print(conv.str_uw(12345))
        txt.spc()
        txt.print(conv.str_ubhex(171))
        txt.spc()
        txt.print_uw(tools.twice(21))
        txt.nl()
    }
}

tools {
    private sub hidden(uword v) -> uword {
        return v * 2
    }

    sub twice(uword v) -> uword {
        return hidden(v)
    }
}
