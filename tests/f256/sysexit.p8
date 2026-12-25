; sys.exit from a subroutine, and from code in an overlay: the program ends there.
%import textio
main {
    sub start() {
        txt.print("before\n")
        far.leave()
        txt.print("not reached\n")
    }
}
far {
    %overlay 1
    sub leave() {
        deeper()
    }
    sub deeper() {
        sys.exit(0)
    }
}
