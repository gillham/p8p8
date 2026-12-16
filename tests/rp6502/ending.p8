%import textio
%zeropage basicsafe

; The Picocomputer 6502's own start and end (make rp6502cmp): the console's newline,
; a wait of frames, and a program that ends in the middle with sys.exit(), whose
; number is what the emulator ends with, as the program does on the host.
main {
    sub start() {
        txt.print("first line\n")
        txt.print("second")
        txt.nl()
        sys.wait(3)
        sys.waitvsync()
        txt.print_ub(deep(4))
        txt.nl()
        leave()
        txt.print("not reached\n")
    }

    sub deep(ubyte n) -> ubyte {
        if n == 0
            return 1
        return deep(n - 1) + 1
    }

    sub leave() {
        txt.print("leaving\n")
        sys.exit(3)
    }
}
