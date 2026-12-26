; The F256 with flat memory: overlays are banks of code.  A subroutine in bank 1 and one
; in bank 3 say where they run; they call each other, the main program and the library
; (and through it the kernel, which waits with interrupts on); a loop in a bank runs for
; a second while the clock goes on; a subroutine of the main program is called through
; a pointer from a bank; and xmem's area begins after the highest bank of code.
%import textio
%import xmem
%zeropage basicsafe

main {
    ubyte[8] data = [1, 2, 3, 4, 5, 6, 7, 8]
    ubyte[8] back
    uword calls

    sub start() {
        txt.print("banks ")
        txt.print_ub(bank())
        txt.spc()
        txt.print_ub(far.where())
        txt.spc()
        txt.print_ub(other.where())
        txt.nl()

        txt.print_ub(far.sum(3, 4))
        txt.spc()
        txt.print_ub(other.twice(21))
        txt.spc()
        txt.print_uw(far.words(1000, 234))
        txt.nl()

        far.speak()
        other.through(&counted)
        txt.print("through a pointer ")
        txt.print_uw(calls)
        txt.nl()

        uword before = cbm.RDTIM16()
        uword spun = other.spin()
        uword ticks = cbm.RDTIM16() - before
        txt.print("spun ")
        txt.print_uw(spun)
        txt.print(" clock went on ")
        txt.print_bool(ticks >= 20)
        txt.nl()

        txt.print("waited in a bank ")
        txt.print_bool(far.wait(10) >= 10)
        txt.nl()

        txt.print_bool(xmem.init())
        txt.print(" first block ")
        txt.print_ubhex(xdev.first_block, true)
        txt.spc()
        long r = xmem.reserve("r", 9000)
        txt.print_ulhex(r, true)
        xmem.stash(&data, r + 8190, 8)
        txt.spc()
        txt.print_ub(far.peek_at(r + 8197))
        xmem.fetch(&back, r + 8190, 8)
        txt.spc()
        txt.print_ub(back[0])
        txt.nl()
    }

    sub counted() {
        calls++
    }

    asmsub bank() -> ubyte @A {
        %asm {{
            phk
            pla
            rts
        }}
    }
}

far {
    %overlay 1

    sub where() -> ubyte {
        return main.bank()
    }

    ; (the bank this code is in: the same three bytes, here)
    asmsub here() -> ubyte @A {
        %asm {{
            phk
            pla
            rts
        }}
    }

    sub sum(ubyte a, ubyte b) -> ubyte {
        return a + b + other.twice(1)
    }

    sub words(uword a, uword b) -> uword {
        uword total = 0
        repeat 10
            total += a + b
        return total / 5
    }

    sub speak() {
        txt.print("text from bank ")
        txt.print_ub(here())
        txt.spc()
        txt.print_ub(other.here())
        txt.nl()
    }

    sub wait(ubyte frames) -> uword {
        uword before = cbm.RDTIM16()
        sys.wait(frames)
        return cbm.RDTIM16() - before
    }

    sub peek_at(long at) -> ubyte {
        return @(at)
    }
}

other {
    %overlay 3

    sub where() -> ubyte {
        return main.bank()
    }

    asmsub here() -> ubyte @A {
        %asm {{
            phk
            pla
            rts
        }}
    }

    sub twice(ubyte a) -> ubyte {
        return a * 2
    }

    sub through(uword routine) {
        repeat 300
            void call(routine)
    }

    ; about a second of work, with interrupts on
    sub spin() -> uword {
        uword n = 0
        uword i
        repeat 30 {
            for i in 0 to 9999
                n += i & 3
        }
        return n
    }
}
