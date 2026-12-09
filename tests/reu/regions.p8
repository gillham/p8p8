%import textio
%import xmem
%zeropage basicsafe

; Regions of the REU by name (make reucheck).  init() again stands for the next program:
; what it finds is what an earlier one left.

main {
    ubyte[16] data
    ubyte[16] back

    sub start() {
        if not xmem.init() {
            txt.print("init false\n")
            void xmem.reserve("one", 16384)
            void xmem.require()
            txt.print("done\n")
            return
        }
        txt.print("base ")
        txt.print_ub(xmem.base_bank)
        txt.print(" catalog ")
        txt.print_bool(xmem.catalog)
        txt.nl()

        ; scratch regions, upwards from behind the catalog
        long one = xmem.reserve("one", 16384)
        long two = xmem.reserve("two", 1000)
        txt.print("scratch ")
        show(one)
        show(two)
        show(xmem.reserve("one", 16384))        ; the same again
        txt.nl()

        ; where the catalog has them: the first entry after the overlays' own is $60 from
        ; the area's start (its name is there), and nothing of the catalog is beyond $1000
        reu.fetch(&back, mklong2(xmem.base_bank, $0060), 3)
        txt.print("entry ")
        txt.print_bool(back[0] == 'o' and back[1] == 'n' and back[2] == 'e')
        reu.fetch(&back, mklong2(xmem.base_bank, $0fe0), 16)       ; the last slot: empty
        txt.spc()
        txt.print_ub(back[0] | back[15])
        txt.nl()

        ; a kept region, from the REU's end
        long text = xmem.keep("text", 65536)
        txt.print("kept ")
        show(text)
        txt.print_bool(xmem.found)
        txt.spc()
        show(xmem.free())
        txt.nl()
        ubyte i
        for i in 0 to 15
            data[i] = i * 3 + 1
        reu.stash(&data, text + 1000, 16)
        xmem.set_used("text", 1016, 7)
        reu.stash(&data, one, 16)

        ; the next program
        void xmem.init()
        txt.print("next: catalog ")
        txt.print_bool(xmem.catalog)
        txt.spc()
        show(xmem.find("one"))                  ; 0: not this program's
        long again = xmem.keep("text", 65536)
        txt.print_bool(xmem.found)
        txt.spc()
        txt.print_bool(again == text)
        txt.spc()
        txt.print_uw(lsw(xmem.region_used))
        txt.spc()
        txt.print_uw(xmem.region_id)
        reu.fetch(&back, again + 1000, 16)
        txt.spc()
        txt.print_ub(back[15])
        txt.nl()

        ; its own scratch region starts where the first program's did
        txt.print("its own ")
        txt.print_bool(xmem.reserve("mine", 5000) == one)
        txt.spc()
        txt.print_bool(xmem.require())
        txt.nl()

        ; more than there is
        txt.print("too much ")
        show(xmem.reserve("huge", xmem.free() + 1))
        txt.print_bool(xmem.failed)
        txt.nl()
        void xmem.require()

        ; what require() says when it could never fit: more than this REU, more than any
        void xmem.reserve("larger", reu.size() - 256)
        void xmem.require()
        void xmem.reserve("largest", $01000000)
        void xmem.require()

        ; a region of no size is not given out
        void xmem.init()
        txt.print("nothing ")
        txt.print_bool(xmem.keep("empty", 0) == 0)
        txt.spc()
        txt.print_bool(xmem.reserve("empty", 0) == 0)
        txt.spc()
        txt.print_bool(xmem.failed)
        txt.spc()
        txt.print_bool(xmem.find("empty") == 0)
        txt.nl()

        ; released: the room is there again
        xmem.release("text")
        txt.print("released ")
        show(xmem.find("text"))
        txt.print_bool(xmem.floor_page == xdev.pages())
        txt.nl()

        ; a catalog that is there decides where the area is: one at 0, on any REU
        xmem.release("mine")
        reu.fill(mklong2(xmem.base_bank, 0), $1000, 0)          ; no catalog any more
        xmem.base_choice = 0
        void xmem.init()
        void xmem.keep("old", 256)
        xmem.base_choice = 255
        void xmem.init()
        txt.print("found at ")
        txt.print_ub(xmem.base_bank)
        txt.spc()
        txt.print_bool(xmem.find("old") != 0)
        txt.nl()
        reu.fill(0, $1000, 0)
        txt.print("done\n")
    }

    ; an address as bank and offset
    sub show(long address) {
        txt.print_ubhex(lsb(msw(address)), false)
        txt.chrout(':')
        txt.print_uwhex(lsw(address), false)
        txt.spc()
    }
}
