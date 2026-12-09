%import textio
%import xmem
%zeropage basicsafe

; Regions by name on any machine with extended memory (make reucheck; the X16's banked
; RAM here: regions.p8 is the REU's).  init() again stands for the next program.

main {
    ubyte[16] data
    ubyte[16] back

    sub start() {
        txt.print("xmem ")
        txt.print_bool(xmem.init())
        txt.spc()
        txt.print_bool(xmem.ALWAYS)
        txt.spc()
        txt.print_bool(xmem.OVERLAYS)
        txt.spc()
        txt.print_uw(xmem.size_kb())
        txt.nl()
        long one = xmem.reserve("one", 20000)       ; across the end of a bank
        long two = xmem.reserve("two", 1000)
        txt.print("scratch ")
        show(one)
        show(two)
        txt.nl()
        long text = xmem.keep("text", 30000)
        txt.print("kept ")
        txt.print_bool(xmem.found)
        txt.spc()
        txt.print_bool(text + 30208 == mklong(0, msb(xdev.pages()), lsb(xdev.pages()), 0))      ; whole pieces of 256
        ubyte i
        for i in 0 to 15
            data[i] = i * 3 + 1
        xmem.stash(&data, text + 8190, 16)          ; across the end of a bank
        xmem.set_used("text", 9000, 7)
        xmem.fill(one, 20000, $5a)
        xmem.fetch(&back, one + 19990, 16)
        txt.spc()
        txt.print_ub(back[9])
        txt.nl()

        void xmem.init()                            ; the next program
        txt.print("next ")
        txt.print_bool(xmem.catalog)
        txt.spc()
        txt.print_bool(xmem.find("one") == 0)
        long again = xmem.keep("text", 30000)
        txt.spc()
        txt.print_bool(xmem.found)
        txt.spc()
        txt.print_bool(again == text)
        txt.spc()
        txt.print_uw(lsw(xmem.region_used))
        xmem.fetch(&back, again + 8190, 16)
        txt.spc()
        txt.print_ub(back[15])
        txt.nl()

        txt.print("too much ")
        txt.print_bool(xmem.reserve("huge", xmem.free() + 1) == 0)
        txt.nl()
        void xmem.require()
        xmem.release("text")
        txt.print("released ")
        txt.print_bool(xmem.find("text") == 0)
        txt.nl()
        txt.print("done\n")
    }

    sub show(long address) {
        txt.print_ubhex(lsb(msw(address)), false)
        txt.chrout(':')
        txt.print_uwhex(lsw(address), false)
        txt.spc()
    }
}
