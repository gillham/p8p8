%import textio
%import keyboard
%zeropage basicsafe

; The scanner on a real C128's keyboard, with nobody at it (make keycheck): turned on, the
; machine's clock goes on (the KERNAL's routine still runs behind the scan), no key
; comes and none is down; turned off, the KERNAL's vectors are back.

main {
    ; (ten thousand bytes, so that the scanner is above $4000, where the BASIC ROM is when
    ; an interrupt arrives: what the routine in low memory is for)
    asmsub padding() {
        %asm {{
            rts
            .fill  10000, 0
            ; !notreached!
        }}
    }

    sub start() {
        padding()
        uword before = cbm.RDTIM16()
        keyboard.on()
        while cbm.RDTIM16() - before < 30 {
        }
        txt.print("on: the clock went on\n")
        ubyte down = 0
        ubyte i
        ^^ubyte all = keyboard.matrix()
        for i in 0 to kdev.ROWS - 1
            down |= all[i]
        txt.print_bool(keyboard.waiting())
        txt.spc()
        txt.print_ub(down)
        txt.spc()
        txt.print_ub(keyboard.mods())
        txt.spc()
        txt.print_bool(keyboard.ghosted)
        txt.spc()
        txt.print_bool(peekw($0314) == kdev.STUB_AT)
        txt.spc()
        txt.print_bool(peekw($033a) == $c6c4)
        txt.spc()
        txt.print_bool(&kcore.step >= $4000)
        txt.nl()
        ; what the keys are, from the KERNAL's tables: A, with shift, with C=, CTRL-S, F1,
        ; and the C128's own: ESC, TAB, the 5 of the number pad, cursor up of the top row
        txt.print_ub(kdev.key_of(10))
        txt.spc()
        txt.print_ub(kdev.typed_of(10, keyboard.SHIFT_RIGHT))
        txt.spc()
        txt.print_ub(kdev.typed_of(10, keyboard.COMMODORE))
        txt.spc()
        txt.print_ub(kdev.key_of(13))
        txt.spc()
        txt.print_ub(kdev.typed_of(13, keyboard.CONTROL))
        txt.spc()
        txt.print_ub(kdev.key_of(kdev.F1))
        txt.nl()
        txt.print_ub(kdev.key_of(kdev.ESC))
        txt.spc()
        txt.print_ub(kdev.key_of(kdev.TAB))
        txt.spc()
        txt.print_ub(kdev.typed_of(66, keyboard.ALT))
        txt.spc()
        txt.print_ub(kdev.key_of(kdev.TOP_UP))
        txt.spc()
        txt.print_ub(kdev.typed_of(kdev.CURSOR_DOWN, keyboard.SHIFT_LEFT))
        txt.nl()
        keyboard.off()
        txt.print("off: ")
        txt.print_bool(peekw($0314) == $fa65)
        txt.spc()
        txt.print_bool(peekw($033a) == $c5e1)
        txt.nl()
        ; and the machine still runs
        before = cbm.RDTIM16()
        while cbm.RDTIM16() - before < 10 {
        }
        txt.print("done\n")
    }
}
