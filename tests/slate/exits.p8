; sys.exit in the middle of a line, from a subroutine: what was printed is written
; before the program ends.
%import textio

main {
    sub deep() {
        txt.print("leaving")
        sys.exit(7)
    }
    sub start() {
        txt.print("start\n")
        deep()
        txt.print("not reached\n")
    }
}
