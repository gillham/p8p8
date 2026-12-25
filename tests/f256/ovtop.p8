; An overlay called while a block from the top of xmem's area is in the window (on a
; machine with 2 MB such a block's number has upper bits, an overlay's has none).
%import textio
%import xmem
main {
    sub start() {
        void xmem.init()
        long top = xmem.keep("top", 16384)
        uword p = xmem.map(top + 100)
        p[0] = 77
        txt.print_ub(far.sum(3, 4))
        txt.spc()
        txt.print_ub(@(p))
        txt.spc()
        txt.print_ub(far.look(p))
        txt.spc()
        txt.print_bool(xdev.block_of(top + 100) == xdev.window(xdev.OWN_BLOCK))
        txt.nl()
        xmem.release("top")
    }
    sub at(uword p) -> ubyte {
        return @(p)
    }
}
far {
    %overlay 1
    sub sum(ubyte a, ubyte b) -> ubyte {
        return a + b + inner(1)
    }
    sub inner(ubyte a) -> ubyte {
        return a + other.twice(1)
    }
    ; out of the overlay into main memory: the block is there again
    sub look(uword p) -> ubyte {
        return main.at(p)
    }
}
other {
    %overlay 2
    sub twice(ubyte a) -> ubyte {
        return a * 2
    }
}
