; A block in an overlay of which nothing is used: the overlay is empty, but the block's
; constants are still defined in the main program, so its name has to be there.
%import textio
%zeropage basicsafe

main {
    sub start() {
        if features.ON
            extra.run()
        txt.print("ok\n")
    }
}

features {
    %option ignore_unused
    const bool ON = false
}

extra {
    %overlay 1
    %option ignore_unused
    const ubyte VERSION = 1
    ubyte value

    sub run() {
        value = VERSION
        txt.print_ub(value)
    }
}
