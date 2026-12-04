%import textio
%zeropage basicsafe

; Overlays on the TRS-80 Model 4 with 128 KB (make m4overlay): calls between two overlays
; and the main program with arguments in registers, results of every size, recursion that
; goes from one overlay to the other and back, subroutines called through pointers, the
; clock asked from an overlay, and strings and arrays that are in an overlay with its code.

%overlay 1, first
%overlay 2, second

main {
    uword[] ways = [&first.triple, &second.square, &main.plain]

    sub start() {
        txt.print("calls ")
        txt.print_ub(first.low(200, 1000, 50000))
        txt.spc()
        txt.print_uw(second.square(123))
        txt.spc()
        txt.print_l(second.wide(70000, 3))
        txt.spc()
        txt.print_bool(second.even(10))
        txt.print_bool(second.even(7))
        txt.nl()

        ; down through the two overlays in turn, and back up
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
        txt.spc()
        txt.print_uw(last.counted())
        txt.nl()

        ; where things are, the clock from an overlay, data in an overlay
        txt.print_bool(&first.low >= $8000)
        txt.print_bool(&main.plain >= $8000)
        txt.print_bool(first.where_title() >= $8000)
        txt.print_bool(first.where_state() >= $8000)
        txt.spc()
        txt.print_bool(first.clock_moves())
        txt.spc()
        first.show()
        first.mark('*')
        txt.spc()
        txt.print_uw(second.total())
        txt.spc()
        first.show()
        txt.nl()
    }

    uword argument = 7

    sub plain() -> uword {
        return 4242
    }

    sub moved(uword a) -> uword {
        return a + first.low(1, 2, 3)
    }

    sub shout(str text) -> ubyte {
        txt.print(text)
        ubyte n = 0
        while text[n] != 0
            n++
        return n
    }
}

first {
    %option overlay_data
    str title = "space man"
    ubyte[] colours = [3, 14, 15, 92]
    ubyte shown                     ; (no value: main memory)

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

    sub fib(uword n) -> uword {
        last.calls++
        if n < 2
            return n
        return second.fib(n - 1) + second.fib(n - 2)
    }

    sub clock_moves() -> bool {
        uword before = sys.ticks()
        sys.wait(10)
        return sys.ticks() != before
    }

    sub show() {
        shown++
        txt.print(title)
        txt.print(" by many")
        txt.print_ub(main.shout(" hands") + colours[3] + shown)
    }

    sub mark(ubyte c) {
        title[0] = c
        colours[3]++
    }

    sub where_title() -> uword {
        return &title
    }

    sub where_state() -> uword {
        return &shown
    }
}

second {
    %option overlay_data
    uword[] @nosplit table = [1000, 2000, 3000, 4]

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
        return first.fib(n - 1) + first.fib(n - 2)
    }

    sub wide(long a, ubyte b) -> long {
        return a * b + main.moved(1)
    }

    sub even(ubyte n) -> bool {
        return n & 1 == 0
    }

    sub total() -> uword {
        uword sum = 0
        ubyte i
        for i in 0 to 3
            sum += table[i]
        return sum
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
