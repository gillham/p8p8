%import textio
%import xstream
%import xrects
%zeropage basicsafe

; The containers on a region of extended memory (make reucheck): a stream that grows past
; 64 KB, a kept stream found by the next program, and a stack of screen rectangles.

main {
    ubyte[xstream.STATE] download
    ubyte[xstream.STATE] kept
    ubyte[xrects.STATE] saved
    ubyte[250] buffer
    const uword SCREEN = $0400

    sub start() {
        void xmem.init()

        ; 300 pieces of 250 bytes: 75,000 bytes, across a bank's end
        txt.print("stream ")
        txt.print_bool(xstream.open(&download, "download", 80000))
        uword n
        ubyte i
        for n in 0 to 299 {
            for i in 0 to 249
                buffer[i] = lsb(n) + i
            if not xstream.append(&download, &buffer, 250)
                txt.print("no room ")
        }
        txt.spc()
        show(xstream.length(&download))
        show(xstream.room(&download))
        ; the pieces again, from the last to the first
        uword wrong = 0
        for n in 299 downto 0 {
            if xstream.read(&download, mklong2(0, n) * 250, &buffer, 250) != 250
                wrong++
            for i in 0 to 249 {
                if buffer[i] != lsb(n) + i
                    wrong++
            }
        }
        txt.print_uw(wrong)
        ; at the end there are fewer than asked for, behind it none
        txt.spc()
        txt.print_uw(xstream.read(&download, 74900, &buffer, 250))
        txt.spc()
        txt.print_uw(xstream.read(&download, 75000, &buffer, 250))
        ; more than fits
        for n in 0 to 30
            void xstream.append(&download, &buffer, 250)
        txt.nl()
        txt.print("stream full ")
        show(xstream.length(&download))
        txt.nl()

        ; a kept stream, and the next program
        txt.print("kept ")
        void xstream.open_kept(&kept, "notes", 1000)
        txt.print_bool(xmem.found)
        for i in 0 to 99
            buffer[i] = i * 2
        void xstream.append(&kept, &buffer, 100)
        xstream.keep(&kept, "notes", 3)
        void xmem.init()
        void xstream.open_kept(&kept, "notes", 1000)
        txt.spc()
        txt.print_bool(xmem.found)
        txt.spc()
        show(xstream.length(&kept))
        txt.print_uw(xmem.region_id)
        buffer[99] = 0
        void xstream.read(&kept, 0, &buffer, 100)
        txt.spc()
        txt.print_ub(buffer[99])
        txt.nl()
        xmem.release("notes")

        ; the screen under two windows, one over the other
        txt.print("rects ")
        txt.print_bool(xrects.open(&saved, "saved", 2000))
        uword outer = SCREEN + 15 * 40 + 4
        uword inner = SCREEN + 17 * 40 + 8
        paint(outer, 20, 6, 1)
        void xrects.save(&saved, outer, 20, 6, 40)
        paint(outer, 20, 6, 2)                      ; the first window
        void xrects.save(&saved, inner, 6, 3, 40)
        paint(inner, 6, 3, 3)                       ; the second, on top of it
        txt.spc()
        txt.print_uw(xrects.depth(&saved))
        txt.spc()
        txt.print_ub(@(inner))
        void xrects.restore(&saved)
        txt.spc()
        txt.print_ub(@(inner))                      ; the first window again
        txt.spc()
        txt.print_ub(@(inner + 2 * 40 + 5))
        void xrects.restore(&saved)
        txt.spc()
        txt.print_ub(@(inner))                      ; and what was there before
        txt.spc()
        txt.print_ub(@(outer + 5 * 40 + 19))
        txt.spc()
        txt.print_bool(xrects.restore(&saved))          ; nothing left
        ; one that does not fit
        txt.nl()
        txt.print("rects full ")
        txt.print_bool(xrects.save(&saved, SCREEN, 40, 25, 40))
        txt.spc()
        txt.print_bool(xrects.save(&saved, SCREEN, 40, 25, 40))
        void xrects.drop(&saved)
        txt.spc()
        txt.print_uw(xrects.depth(&saved))
        paint(outer, 20, 6, 32)
        txt.nl()
        txt.print("done\n")
    }

    sub paint(uword corner, ubyte width, ubyte height, ubyte value) {
        ubyte row
        ubyte column
        for row in 0 to height - 1 {
            for column in 0 to width - 1
                @(corner + row * $0028 + column) = value
        }
    }

    sub show(long value) {
        txt.print_uw(msw(value))
        txt.chrout(':')
        txt.print_uw(lsw(value))
        txt.spc()
    }
}
