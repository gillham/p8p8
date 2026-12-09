%import textio
%import xmem
%zeropage basicsafe

; A program with overlays that finds kept data where its overlays would go (make
; reucheck): it says so and ends, and the data are not overwritten.

main {
    sub start() {
        void xmem.init()
        ; what a program without overlays could have left: a kept region down to the
        ; catalog's end
        xmem.next_page = mkword(xmem.base_bank, $10)
        if xmem.keep("all", xmem.free()) == 0
            txt.print("full: not kept\n")
        txt.print("full ")
        txt.print_bool(xmem.floor_page == xmem.next_page)
        txt.nl()
        txt.print_ub(first.one(4))
        txt.print("not reached\n")
    }
}

first {
    %overlay 1
    sub one(ubyte n) -> ubyte {
        return n + 1
    }
}
