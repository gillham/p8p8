; A word through a pointer that begins within the reach of the 6502's Y register and
; ends beyond it (pointer + 255), written and read.
%import textio

main {
    ^^ubyte buf = memory("farword", 600, 0)

    sub start() {
        buf[254] = 1
        buf[257] = 2
        pokew(buf + 255, $beef)
        txt.print_uwhex(peekw(buf + 255), true)
        txt.spc()
        txt.print_ub(buf[254])
        txt.spc()
        txt.print_ub(buf[255])
        txt.spc()
        txt.print_ub(buf[256])
        txt.spc()
        txt.print_ub(buf[257])
        txt.nl()
        ^^uword wp = (buf + 1) as ^^uword
        wp[127] = $1234
        txt.print_uwhex(wp[127], true)
        txt.spc()
        txt.print_ub(buf[255])
        txt.spc()
        txt.print_ub(buf[256])
        txt.nl()
    }
}
