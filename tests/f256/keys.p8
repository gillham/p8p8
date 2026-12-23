; The keys: txt.waitkey gives ASCII (and the kernel's codes for the cursor keys and F1),
; cbm.GETIN does not wait, txt.input_chars shows what is typed and takes Backspace.
%import textio

main {
    ubyte[40] line

    sub start() {
        txt.print_ub(cbm.GETIN2())
        txt.nl()
        repeat 9 {
            txt.print_ub(txt.waitkey())
            txt.spc()
        }
        txt.nl()
        ubyte n = txt.input_chars(&line)
        txt.nl()
        txt.print_ub(n)
        txt.spc()
        txt.print(&line)
        txt.nl()
        txt.print_ub(cbm.GETIN2())
        txt.nl()
    }
}
