%import textio
%import zx128
%zeropage basicsafe

; Overlays on the ZX Spectrum 128 (make zxoverlay): calls between five overlays and the
; main program with arguments in registers, results of every size, recursion that goes
; from one overlay to another and back, subroutines called through pointers, and a bank
; of the program's own data that is still chosen after a call into an overlay.

%overlay 5, last

main {
    uword[] ways = [&first.triple, &second.square, &main.plain]

    sub start() {
        txt.print("calls ")
        txt.print_bool(zx128.available())
        txt.spc()
        txt.print_ub(first.low(200, 1000, 50000))
        txt.spc()
        txt.print_uw(second.square(123))
        txt.spc()
        txt.print_l(third.wide(70000, 3))
        txt.spc()
        txt.print_bool(third.even(10))
        txt.print_bool(third.even(7))
        txt.nl()

        ; down through two overlays in turn, and back up
        txt.print_uw(first.sum_to(40))
        txt.spc()
        txt.print_uw(second.fib(15))
        txt.spc()
        ; through pointers: from the main program and from an overlay
        ubyte k
        for k in 0 to 2 {
            txt.print_uw(call(ways[k]))
            txt.spc()
        }
        txt.print_uw(last.through(&second.square))
        txt.nl()

        ; a bank of data: chosen by the main program, and still there after the calls
        zx128.bank(6)
        @($c000) = 77
        @($ffff) = 88
        uword r = first.sum_to(10) + second.fib(10)
        txt.print_uw(r)
        txt.spc()
        txt.print_ub(zx128.current_bank())
        txt.spc()
        txt.print_ub(@($c000))
        txt.spc()
        txt.print_ub(@($ffff))
        zx128.bank(0)
        txt.spc()
        txt.print_ub(zx128.current_bank())
        txt.spc()
        txt.print_uw(last.counted())
        txt.nl()
    }

    uword argument = 7

    sub plain() -> uword {
        return 4242
    }

    sub moved(uword a) -> uword {
        %overlay 4
        return a + first.low(1, 2, 3)
    }
}

first {
    %overlay 1

    sub low(ubyte a, uword b, uword c) -> ubyte {
        return a + lsb(b) + msb(c)
    }

    sub triple() -> uword {
        return main.argument * 3
    }

    ; 1 + 2 + ... + n, every other step in the other overlay
    sub sum_to(uword n) -> uword {
        last.calls++
        if n == 0
            return 0
        return n + second.sum_to(n - 1)
    }
}

second {
    %overlay 2

    sub square(uword n) -> uword {
        if n == 0
            n = main.argument
        return n * n
    }

    sub sum_to(uword n) -> uword {
        last.calls++
        if n == 0
            return 0
        return n + first.sum_to(n - 1)
    }

    sub fib(uword n) -> uword {
        if n < 2
            return n
        return third.fib(n - 1) + third.fib(n - 2)
    }
}

third {
    %overlay 3

    sub wide(long a, ubyte b) -> long {
        return a * b + main.moved(1)
    }

    sub even(ubyte n) -> bool {
        return n & 1 == 0
    }

    sub fib(uword n) -> uword {
        last.calls++
        if n < 2
            return n
        return second.fib(n - 1) + second.fib(n - 2)
    }
}

last {
    uword calls

    sub through(uword way) -> uword {
        main.argument = 12
        return call(way)
    }

    sub counted() -> uword {
        return calls
    }
}
