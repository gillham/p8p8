%import textio
%zeropage basicsafe

; Calls with a long among their arguments, and longs taken apart, in the shapes the
; 45GS02's code treats on their own: a long expression stored in the parameter before
; the other arguments are loaded; a long variable that is read where it is while
; bytes and words are computed beside it; a store to that variable in between.

main {
    long base = $12345678
    long other = $00010000
    uword offset = $0123
    ubyte index = 7
    ubyte[4] bytes = [1, 2, 3, 4]

    sub show(uword tag, long value, ubyte extra) {
        txt.print_uwhex(tag, true)
        txt.spc()
        txt.print_ulhex(value, true)
        txt.spc()
        txt.print_ub(extra)
        txt.nl()
    }

    sub two(long a, uword mid, long b) {
        txt.print_ulhex(a, true)
        txt.spc()
        txt.print_uwhex(mid, true)
        txt.spc()
        txt.print_ulhex(b, true)
        txt.nl()
    }

    sub pass(long value) -> long {
        return value + 1
    }

    sub again(long value, ubyte depth) {
        ; the parameter itself among the arguments of a call to the same subroutine
        if depth != 0
            again(value + depth, depth - 1)
        else
            show(depth, value, depth)
    }

    sub start() {
        show(1, base + (index as uword) * 2, 2)
        show(2, base + offset, 20)
        show(offset, base - offset, index)
        show(3, base, index)                        ; the variable itself
        show(4, base + other, bytes[index & 3])
        two(base + offset, offset + 1, other - offset)
        two(base, msw(base), base + 1)
        show(5, pass(base + offset), lsb(offset))   ; a call inside the argument
        show(lsw(base), base + index, msb(msw(base)))
        again(base, 3)

        ; the variable is stored to between its load and its use
        long kept = base
        base += 16
        show(6, kept + offset, lsb(lsw(base)))
        long sum = base + offset
        offset++
        show(7, sum, lsb(offset))
        show(8, sum + offset, msb(offset))          ; used again after the call

        ubyte k
        for k in 0 to 3 {
            show(k, base + (k as uword) * 256, bytes[k])
            base += other
        }
        uword parts = lsw(base) + msw(base)
        show(parts, base, lsb(msw(base)))
        ; Left out until upstream is fixed: the reference compiler's 6502 code takes the
        ; wrong branch of this comparison of a long sum (master at 66091520), so the
        ; emulator suites differ on it.  To come back when it is right there.
        ; if base + offset > $12380000
        ;     txt.print("above\n")
        if msw(base + offset) == $1238
            txt.print("1238\n")
    }
}
