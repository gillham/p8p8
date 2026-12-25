; Overlays and xmem together: xmem's area begins after the highest overlay's block, and
; a region's block stays in the window across code that runs in an overlay.
%import textio
%import xmem
main {
    ubyte[8] data = [1,2,3,4,5,6,7,8]
    ubyte[8] back
    sub start() {
        txt.print_bool(xmem.init())
        txt.spc()
        txt.print_bool(xmem.OVERLAYS)
        txt.print(" first block ")
        txt.print_ubhex(xdev.first_block, true)
        txt.nl()
        long r = xmem.reserve("r", 9000)
        txt.print_ulhex(r, true)
        txt.nl()
        xmem.stash(&data, r + 8190, 8)
        uword p = xmem.map(r + 8190)        ; the block stays in the window
        txt.print_ub(far.sum(3, 4))         ; and code in an overlay runs there meanwhile
        txt.spc()
        txt.print_ub(@(p))                  ; the window is the region's again
        txt.spc()
        txt.print_ub(other.twice(21))
        txt.spc()
        xmem.fetch(&back, r + 8190, 8)
        txt.print_ub(back[7])
        txt.nl()
        void xdev.window(xdev.OWN_BLOCK)
    }
}
far {
    %overlay 1
    sub sum(ubyte a, ubyte b) -> ubyte {
        return a + b + other.twice(1)
    }
}
other {
    %overlay 3
    sub twice(ubyte a) -> ubyte {
        return a * 2
    }
}
