%import textio
%import xrects
%import xstream
%zeropage basicsafe

; A machine without extended memory (make reucheck): the modules are there, AVAILABLE is
; false, and everything fails cleanly.

main {
    ubyte[xrects.STATE] saved
    ubyte[xstream.STATE] stream
    ubyte[4] data

    sub start() {
        txt.print("none ")
        txt.print_bool(xmem.AVAILABLE)
        txt.spc()
        txt.print_bool(xmem.init())
        txt.spc()
        txt.print_bool(xrects.open(&saved, "saved", 2000))
        txt.spc()
        txt.print_bool(xrects.save(&saved, &data, 2, 2, 2))
        txt.spc()
        txt.print_bool(xrects.restore(&saved))
        txt.nl()
        txt.print("none ")
        txt.print_bool(xstream.open(&stream, "stream", 2000))
        txt.spc()
        txt.print_bool(xstream.append(&stream, &data, 4))
        txt.spc()
        txt.print_uw(xstream.read(&stream, 0, &data, 4))
        txt.nl()
        if xmem.AVAILABLE
            txt.print("left out\n")
        void xmem.require()
    }
}
