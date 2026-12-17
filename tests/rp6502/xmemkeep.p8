%import textio
%import xmem
%zeropage basicsafe

; Regions of XRAM by name.  init() again stands for the next program: what it finds
; is what an earlier one left.

main {
    ubyte[16] data
    ubyte[16] back

    sub start() {
        txt.print_bool(xmem.AVAILABLE)
        txt.spc()
        txt.print_bool(xmem.OVERLAYS)
        txt.spc()
        txt.print_bool(xmem.init())
        txt.print(" base ")
        txt.print_ub(xmem.base_bank)
        txt.print(" catalog ")
        txt.print_bool(xmem.catalog)
        txt.spc()
        show(xmem.free())
        txt.nl()

        long one = xmem.reserve("one", 4800)
        long two = xmem.reserve("two", 48)
        txt.print("scratch ")
        show(one)
        show(two)
        show(xmem.reserve("one", 4800))
        show(xmem.free())
        txt.nl()

        long text = xmem.keep("text", 8192)
        txt.print("kept ")
        show(text)
        txt.print_bool(xmem.found)
        txt.spc()
        show(xmem.free())
        txt.nl()
        ubyte i
        for i in 0 to 15
            data[i] = i * 3 + 1
        xmem.stash(&data, text + 1000, 16)
        xmem.set_used("text", 1016, 7)
        xmem.stash(&data, one, 16)
        ; XRAM is far memory: the same byte by its long address
        txt.print("far ")
        txt.print_ub(@(text + 1015))
        txt.spc()
        txt.print_ub(@(one + 2))
        txt.nl()

        void xmem.init()
        txt.print("next: catalog ")
        txt.print_bool(xmem.catalog)
        txt.spc()
        show(xmem.find("one"))
        long again = xmem.keep("text", 8192)
        txt.print_bool(xmem.found)
        txt.spc()
        txt.print_bool(again == text)
        txt.spc()
        txt.print_uw(lsw(xmem.region_used))
        txt.spc()
        txt.print_uw(xmem.region_id)
        xmem.fetch(&back, again + 1000, 16)
        txt.spc()
        txt.print_ub(back[15])
        txt.nl()

        txt.print("its own ")
        show(xmem.reserve("mine", 256))
        xmem.fill(again, 8192, $5a)
        xmem.fetch(&back, again + 8190, 2)
        txt.print_ubhex(back[0], false)
        txt.print_ubhex(back[1], false)
        txt.nl()

        ; too much: all that is left and a piece more
        void xmem.reserve("big", xmem.free() + 256)
        txt.print_bool(xmem.failed)
        txt.spc()
        void xmem.require()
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
