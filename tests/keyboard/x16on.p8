%import textio
%import keyboard
%zeropage basicsafe

; The scanner on the Commander X16 (make keycheck).  The KERNAL tells a program of every
; key through a vector; this test is the KERNAL for a moment and tells of keys itself,
; with their numbers, as the keyboard's controller would.

main {
    asmsub tell(ubyte code @A) clobbers(A,X,Y) {
        %asm {{
            php
            sei
            jsr  +
            plp
            rts
+           jmp  (cx16.KEYHDL)
        }}
    }

    ; the same, and what the scanner answers the KERNAL
    asmsub answer(ubyte code @A) clobbers(X,Y) -> ubyte @A {
        %asm {{
            php
            sei
            jsr  +
            plp
            rts
+           jmp  (cx16.KEYHDL)
        }}
    }

    sub frames(ubyte count) {
        uword before = cbm.RDTIM16()
        while cbm.RDTIM16() - before < count {
        }
    }

    sub show() {
        ubyte typed
        ubyte key
        ubyte mods
        while keyboard.waiting() {
            typed, key, mods = keyboard.get()
            txt.print_ub(typed)
            txt.chrout('/')
            txt.print_ub(key)
            txt.chrout('/')
            txt.print_ub(mods)
            txt.chrout('@')
            txt.print_ub(keyboard.position)
            txt.spc()
        }
        txt.nl()
    }

    sub start() {
        uword irq = peekw($0314)
        uword handler = peekw($032e)
        keyboard.repeat_delay = 6
        keyboard.repeat_rate = 2
        keyboard.on()
        frames(5)
        txt.print("on: ")
        txt.print_bool(keyboard.waiting())
        txt.spc()
        txt.print_bool(peekw($0314) != irq)
        txt.nl()

        txt.print("a: ")
        tell(31)
        frames(3)
        tell(31 | $80)
        frames(3)
        show()

        txt.print("shift a, then ctrl s: ")
        tell(kdev.RIGHT_SHIFT)
        frames(2)
        tell(31)
        frames(2)
        tell(31 | $80)
        tell(kdev.RIGHT_SHIFT | $80)
        tell(kdev.LEFT_CONTROL)
        frames(2)
        tell(32)
        frames(2)
        txt.print_ub(keyboard.mods())
        txt.spc()
        tell(32 | $80)
        tell(kdev.LEFT_CONTROL | $80)
        frames(2)
        show()

        txt.print("f1, return, cursor up, esc, pause: ")
        tell(kdev.F1)
        tell(kdev.RETURN)
        tell(kdev.CURSOR_UP)
        tell(kdev.ESC)
        tell(kdev.PAUSE)
        frames(2)
        tell(kdev.F1 | $80)
        tell(kdev.RETURN | $80)
        tell(kdev.CURSOR_UP | $80)
        tell(kdev.ESC | $80)
        tell(kdev.PAUSE | $80)
        frames(2)
        show()

        ; a real keyboard never says that Pause was let go: each press is a STOP all the same
        txt.print("pause three times, never let go: ")
        tell(kdev.PAUSE)
        frames(4)
        tell(kdev.PAUSE)
        frames(4)
        txt.print_bool(keyboard.down(kdev.PAUSE))
        txt.spc()
        tell(kdev.PAUSE)
        frames(12)
        show()

        ; shift with Pause is RUN, as the KERNAL has it; and the KERNAL is told of a key
        ; that is let go (so that it forgets a modifier), not of one that goes down
        txt.print("pause with shift, and the answers: ")
        txt.print_ub(answer(kdev.LEFT_SHIFT))
        txt.spc()
        frames(2)
        tell(kdev.PAUSE)
        frames(4)
        txt.print_ub(answer(kdev.LEFT_SHIFT | $80))
        txt.spc()
        txt.print_ub(answer(31))
        txt.spc()
        txt.print_ub(answer(31 | $80))
        txt.spc()
        frames(2)
        show()

        ; 2, 3, 0 and - are the corners of a rectangle of a matrix; here they are four keys
        txt.print("four at once: ")
        tell(3)
        tell(4)
        tell(11)
        tell(12)
        frames(2)
        txt.print_bool(keyboard.ghosted)
        txt.spc()
        txt.print_bool(keyboard.down(11))
        txt.spc()
        tell(3 | $80)
        tell(4 | $80)
        tell(11 | $80)
        tell(12 | $80)
        frames(2)
        txt.print_bool(keyboard.down(11))
        txt.spc()
        show()

        txt.print("space held: ")
        tell(kdev.SPACE)
        frames(16)
        tell(kdev.SPACE | $80)
        frames(2)
        ubyte count = 0
        while keyboard.waiting() {
            void keyboard.get()
            count++
        }
        txt.print_bool(count >= 3)
        txt.nl()

        keyboard.off()
        txt.print("off: ")
        txt.print_bool(peekw($0314) == irq)
        txt.spc()
        txt.print_bool(peekw($032e) == handler)
        txt.nl()
        txt.print("done\n")
    }
}
