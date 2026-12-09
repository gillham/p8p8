%import textio
%import xpages
%zeropage basicsafe

; Pages in a region of extended memory (make reucheck): more pages than slots, written
; and read in turn, on a machine that copies them (the REU) and on one that has them in
; place (the X16).

main {
    ubyte[xpages.STATE] text
    uword slots = memory("slots", 512, 1)       ; two slots of 256 bytes in one piece
    uword apart = memory("apart", 256, 1)       ; and a third elsewhere
    ubyte[16] check
    const uword PAGES = 40

    sub start() {
        void xmem.init()
        txt.print("pages ")
        txt.print_bool(xpages.open(&text, "text", PAGES, 256, slots, 2))
        xpages.slot(&text, 2, apart)
        txt.spc()
        txt.print_uw(xpages.count(&text))
        ; every page gets its number in all its bytes but the last, which gets 255 less it
        uword page
        uword ptr
        ubyte i
        for page in 0 to PAGES - 1 {
            ptr = xpages.map(&text, page)
            for i in 0 to 254
                ptr[i] = lsb(page)
            ptr[255] = 255 - lsb(page)
            xpages.changed(&text)
        }
        ; read in another order, three apart, twice round
        uword wrong = 0
        repeat 2 {
            page = 0
            repeat PAGES {
                ptr = xpages.map(&text, page)
                if ptr[0] != lsb(page) or ptr[254] != lsb(page) or ptr[255] != 255 - lsb(page)
                    wrong++
                page += 3
                if page >= PAGES
                    page -= PAGES
            }
        }
        txt.spc()
        txt.print_uw(wrong)
        ; a page changed while others come and go
        ptr = xpages.map(&text, 7)
        ptr[100] = 99
        xpages.changed(&text)
        for page in 20 to 30
            void xpages.map(&text, page)
        ptr = xpages.map(&text, 7)
        txt.spc()
        txt.print_ub(ptr[100])
        ; a page that is not there
        txt.spc()
        txt.print_uw(xpages.map(&text, PAGES))
        txt.nl()

        ; after sync() extended memory has it all: read past the pages' own routines
        ptr = xpages.map(&text, 33)
        ptr[1] = 77
        xpages.changed(&text)
        xpages.sync(&text)
        xmem.fetch(&check, xpages.address_of(&text, 33), 16)
        txt.print("pages synced ")
        txt.print_ub(check[0])
        txt.spc()
        txt.print_ub(check[1])
        xmem.fetch(&check, xpages.address_of(&text, 7) + 96, 16)
        txt.spc()
        txt.print_ub(check[4])
        txt.spc()
        txt.print_bool(xmem.MAPPED)
        txt.nl()
        txt.print("done\n")
    }
}
