; The console routines of textio on the Picocomputer 6502: ANSI sequences for the
; terminal (the expected output is console.out, the bytes as the emulator gives them).
%import textio
main {
    sub start() {
        txt.print_ub(txt.width())
        txt.spc()
        txt.print_ub(txt.height())
        txt.nl()
        txt.plot(10, 5)
        txt.print("at 10,5")
        txt.column(40)
        txt.print("col 40")
        txt.color(9)
        txt.setchr(0, 0, '*')
        txt.setcc(1, 0, '#', 2)
        txt.home()
        txt.rvs_on()
        txt.rvs_off()
        txt.cls()
        txt.color(7)
        txt.nl()
    }
}
