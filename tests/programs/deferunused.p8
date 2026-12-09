%import textio
%zeropage basicsafe

; Subroutines with defers that nothing calls are not in the program, and the ones that
; are called still run their defers: at their return, and at sys.exit for those that
; are still open.

main {
    ubyte flag

    sub start() {
        defer txt.print("start's\n")
        used()
        txt.print_ub(flag)
        txt.nl()
        leave()
        txt.print("not reached\n")
    }

    sub used() {
        defer flag += 10
        defer flag += 1
        flag = 5
    }

    sub never() {
        defer flag = 99
        txt.print("never\n")
    }

    sub never_either() {
        defer never()
        flag = 98
    }

    sub leave() {
        defer txt.print("leave's\n")
        sys.exit(0)
    }
}
