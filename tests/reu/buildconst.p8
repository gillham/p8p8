%import textio
%import xmem
%zeropage basicsafe

; p8c_build.OVERLAYS and xmem.OVERLAYS (make reucheck): constants, so what they exclude
; is not in the program.  Built with and without -nooverlays, and for a machine whose
; overlays are not in memory of xmem's.

main {
    sub start() {
        txt.print("build ")
        txt.print_bool(p8c_build.OVERLAYS)
        txt.spc()
        txt.print_bool(xmem.OVERLAYS)
        txt.spc()
        if xmem.AVAILABLE and xmem.OVERLAYS {
            void xmem.init()
            txt.print_bool(xmem.reserve("mine", 1000) != 0)
        }
        else
            txt.print("plain")
        txt.spc()
        txt.print_ub(part.one(4))
        txt.nl()
    }
}

part {
    %overlay 1
    sub one(ubyte n) -> ubyte {
        return n + 1
    }
}
