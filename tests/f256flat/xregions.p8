; xmem on the F256 with flat memory (f256flat): regions by name in the RAM beyond the
; program's 64 KB, copies with the 65816's block moves (also over the end of a bank of
; 64 KB, which a block move does not cross), a region read and written where it is by
; its long address, and init() again, which stands for the next program.
%import textio
%import xmem

main {
    ubyte[16] data
    ubyte[16] back

    sub start() {
        txt.print_bool(xmem.AVAILABLE)
        txt.spc()
        txt.print_bool(xmem.MAPPED)
        txt.spc()
        txt.print_bool(xmem.init())
        txt.print(" kb ")
        txt.print_uw(xmem.size_kb())
        txt.spc()
        show(xmem.free())
        txt.nl()
        ; (whether there was a catalog depends on what ran before: the RAM outlives a reset)

        long one = xmem.reserve("one", 4800)
        long two = xmem.reserve("two", 48)
        txt.print("scratch ")
        show(one)
        show(two)
        show(xmem.reserve("one", 4800))
        show(xmem.free())
        txt.nl()

        long text = xmem.keep("text", 16384)
        txt.print("kept ")
        show(text)
        txt.print_bool(xmem.found)
        txt.spc()
        show(xmem.free())
        txt.nl()
        ubyte i
        for i in 0 to 15
            data[i] = i * 3 + 1
        ; over the end of a block: 8 bytes in one, 8 in the next
        xmem.stash(&data, text + 8184, 16)
        xmem.set_used("text", 8200, 7)
        xmem.fetch(&back, text + 8184, 16)
        txt.print("over the block's end ")
        txt.print_ub(back[0])
        txt.spc()
        txt.print_ub(back[7])
        txt.spc()
        txt.print_ub(back[8])
        txt.spc()
        txt.print_ub(back[15])
        txt.nl()

        ; over the end of a bank, and where it is
        long wide = xmem.reserve("wide", 70000)
        long edge = (wide | $ffff) + 1
        xmem.stash(&data, edge - 8, 16)
        txt.print("over the bank's end ")
        txt.print_ub(@(edge - 8))
        txt.spc()
        txt.print_ub(@(edge - 1))
        txt.spc()
        txt.print_ub(@(edge))
        txt.spc()
        txt.print_ub(@(edge + 7))
        @(edge + 7) = 99
        xmem.fetch(&back, edge - 8, 16)
        txt.spc()
        txt.print_ub(back[15])
        txt.spc()
        txt.print_bool(lsw(edge) == 0)
        txt.nl()

        void xmem.init()
        txt.print("next: catalog ")
        txt.print_bool(xmem.catalog)
        txt.spc()
        show(xmem.find("one"))
        long again = xmem.keep("text", 16384)
        txt.print_bool(xmem.found)
        txt.spc()
        txt.print_bool(again == text)
        txt.spc()
        txt.print_uw(lsw(xmem.region_used))
        txt.spc()
        txt.print_uw(xmem.region_id)
        xmem.fetch(&back, again + 8184, 16)
        txt.spc()
        txt.print_ub(back[15])
        txt.nl()

        xmem.fill(again, 16384, $5a)
        xmem.fetch(&back, again + 16382, 2)
        txt.print("filled ")
        txt.print_ubhex(back[0], false)
        txt.print_ubhex(back[1], false)
        txt.nl()

        void xmem.reserve("big", xmem.free() + 256)
        txt.print_bool(xmem.failed)
        txt.spc()
        void xmem.require()
        txt.nl()
        xmem.release("text")
        show(xmem.find("text"))
        show(xmem.free())
        txt.nl()
    }

    sub show(long value) {
        txt.print_ulhex(value, true)
        txt.spc()
    }
}
