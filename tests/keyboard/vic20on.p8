%import textio
%import keyboard
%zeropage basicsafe

; The scanner on a real VIC-20's keyboard, with nobody at it (make keycheck): turned on, the
; machine's clock goes on, no key comes and none is down; turned off, the KERNAL's
; interrupt routine is back.

main {
    sub start() {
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
        txt.print_bool(peekw($0314) == $eabf)
        txt.nl()
        ; what the keys are, from the KERNAL's tables: A, with shift, with C=, CTRL-S, F1
        txt.print_ub(kdev.key_of(17))
        txt.spc()
        txt.print_ub(kdev.typed_of(17, keyboard.SHIFT_RIGHT))
        txt.spc()
        txt.print_ub(kdev.typed_of(17, keyboard.COMMODORE))
        txt.spc()
        txt.print_ub(kdev.key_of(41))
        txt.spc()
        txt.print_ub(kdev.typed_of(41, keyboard.CONTROL))
        txt.spc()
        txt.print_ub(kdev.key_of(kdev.F1))
        txt.spc()
        txt.print_ub(kdev.typed_of(kdev.CURSOR_DOWN, keyboard.SHIFT_LEFT))
        txt.nl()
        keyboard.off()
        txt.print("off: ")
        txt.print_bool(peekw($0314) == $eabf)
        txt.nl()
        txt.print("done\n")
    }
}
