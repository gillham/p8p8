%import textio
%import xmem
%zeropage basicsafe

; Overlays and regions in one REU (make reucheck): the regions start behind the
; overlays, wherever the area is, and both are intact afterwards.

main {
    ubyte[16] data

    sub start() {
        ubyte early = first.one(1)              ; the overlays are in the REU before the catalog is made
        void xmem.init()
        txt.print("with ")
        txt.print_ub(xmem.base_bank)
        txt.spc()
        long region = xmem.reserve("data", 4096)
        txt.print_ubhex(lsb(msw(region)), false)
        txt.chrout(':')
        txt.print_uwhex(lsw(region), false)
        ubyte i
        for i in 0 to 15
            data[i] = i + 100
        xmem.stash(&data, region, 16)
        txt.spc()
        txt.print_ub(second.two(4))             ; overlay 2 in, and then overlay 1 back from the REU:
        txt.spc()
        txt.print_ub(first.one(4))              ; the catalog must not have been written over it
        for i in 0 to 15
            data[i] = 0
        xmem.fetch(&data, region, 16)
        txt.spc()
        txt.print_ub(data[15])
        txt.spc()
        txt.print_ub(first.one(5))
        txt.nl()
        txt.print("with done\n")
    }
}

first {
    %overlay 1
    sub one(ubyte n) -> ubyte {
        return n + 1
    }
}

second {
    %overlay 2
    sub two(ubyte n) -> ubyte {
        return n * 2
    }
}
