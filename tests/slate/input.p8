; The program's input (tests/slate/input.in is given to it as a file): lines are read
; until it ends, and counted.
%import textio

main {
    ubyte[90] line
    sub start() {
        ubyte lines = 0
        uword chars = 0
        repeat {
            ubyte length = txt.input_chars(&line)
            if txt.eof() and length == 0
                break
            lines++
            chars += length
            txt.chrout('[')
            txt.print(&line)
            txt.print("]\n")
            if txt.eof()
                break
        }
        txt.print_ub(lines)
        txt.spc()
        txt.print_uw(chars)
        txt.nl()
    }
}
