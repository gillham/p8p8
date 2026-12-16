%import textio
%import diskio
%import rp6502_xram
%zeropage basicsafe

; Files in the Picocomputer 6502's ROM file (make rp6502cmp, built with -asset three
; times): one under a name, which is opened as "ROM:greeting", one that the machine
; loads into XRAM at $0100 before the program starts, and one into the program's own
; memory at $E000.  What it must print is assets.out.
main {
    ubyte[80] line
    sub start() {
        if diskio.f_open("ROM:greeting") {
            repeat {
                ubyte n = diskio.f_readline(&line)
                if diskio.f_eof()
                    break
                txt.print_ub(n)
                txt.spc()
                txt.print(&line)
                txt.nl()
            }
            diskio.f_close()
        }
        else
            txt.print("no greeting\n")
        ubyte k
        for k in 0 to 7
            txt.chrout(rp6502_xram.peek8($0100 + k))
        txt.spc()
        for k in 0 to 7
            txt.chrout(@($e000 + k))
        txt.nl()
        txt.print_bool(diskio.f_open("ROM:nothing"))
        txt.nl()
    }
}
