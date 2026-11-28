%import textio
%zeropage basicsafe
main {
    sub start() {
        ubyte i
        for i in 0 to 39 {
            txt.print("line ")
            txt.print_ub(i)
            txt.print(" abcdefghijklmnopqrstuvw")
            txt.nl()
        }
        txt.print("end")
    }
}
