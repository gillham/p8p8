%import textio
%import conv
%zeropage basicsafe

; Code in the cartridge's other banks (overlays): calls into a bank, out of it into the
; main bank and the library, from one bank into another, through pointers both ways,
; a subroutine in assembly that takes and gives registers and the carry, a jump out of
; a bank at a subroutine's end, and the vertical blank while a bank's code runs.
main {
    ubyte blanks
    uword @shared held

    asmsub blank() {
        %asm {{
            inc  p8v_blanks
            rts
        }}
    }

    sub triple() -> ubyte {
        return cx16.r0L * 3
    }

    sub start() {
        snes.on_vblank(&blank)
        txt.print_ub(one.twice(21))
        txt.spc()
        txt.print_uw(two.sum(1000, 234))
        txt.spc()
        txt.print_ub(one.through(&triple, 5))       ; a pointer to the main bank, called in a bank: 15 + 2
        txt.spc()
        held = &two.sum
        txt.print_uw(call(held))                 ; a pointer to a bank's subroutine
        txt.nl()
        bool carry
        ubyte value
        value, carry = one.halve(7)
        txt.print_ub(value)
        txt.spc()
        txt.print_bool(carry)
        txt.spc()
        one.show("a text of the main program")
        txt.nl()
        txt.print_uw(two.fill())
        txt.spc()
        txt.print_ub(three.far_end(9))
        txt.spc()
        ; a bank's code ran for several frames: the blanks went on
        ubyte before = blanks
        two.spin()
        txt.print_bool(blanks - before >= 2)
        txt.nl()
    }
}

one {
    %overlay 1

    sub twice(ubyte v) -> ubyte {
        return v * 2
    }

    sub through(uword routine, ubyte v) -> ubyte {
        cx16.r0L = v
        return lsb(call(routine)) + two.one_more(1)
    }

    asmsub halve(ubyte v @A) -> ubyte @A, bool @Pc {
        %asm {{
            lsr  a
            rts
        }}
    }

    sub show(str text) {
        txt.print(text)             ; the library, with a string of the main bank
        txt.spc()
        txt.print_ub(conv.str2ubyte("77"))
    }
}

two {
    %overlay 2

    uword[40] numbers

    sub sum(uword a, uword b) -> uword {
        return a + b
    }

    sub one_more(ubyte v) -> ubyte {
        return v + 1
    }

    sub fill() -> uword {
        ubyte i
        uword total = 0
        for i in 0 to 39
            numbers[i] = i as uword * 100
        for i in 0 to 39
            total += numbers[i]
        return total
    }

    sub spin() {
        uword n
        for n in 0 to 30000 {
            cx16.r9L++
        }
    }
}

three {
    %overlay 7

    sub far_end(ubyte v) -> ubyte {
        return one.twice(v) + two.one_more(v)       ; from the last bank into two others
    }
}
