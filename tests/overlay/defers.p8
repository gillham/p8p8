%import textio
%zeropage basicsafe

; defer in subroutines of overlays: the deferred statements run at the return, in the
; overlay, and at sys.exit, which the main program's code runs for every subroutine
; that has some pending.

main {
    ubyte flag

    sub start() {
        txt.print_ub(first.with_defer())
        txt.spc()
        txt.print_ub(flag)
        txt.spc()
        txt.print_ub(second.twice(3))
        txt.spc()
        txt.print_ub(flag)
        txt.nl()
        second.leave()
        txt.print("not reached\n")
    }
}

first {
    %overlay 1

    sub with_defer() -> ubyte {
        defer main.flag = 2
        return 5
    }

    sub say(ubyte n) {
        txt.print("deferred ")
        txt.print_ub(n)
        txt.nl()
    }
}

second {
    %overlay 2

    sub twice(ubyte n) -> ubyte {
        defer main.flag += 10
        defer main.flag += first.with_defer()
        return n * 2
    }

    sub leave() {
        defer first.say(main.flag)
        defer main.flag++
        sys.exit(0)
    }
}
