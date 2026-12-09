%import textio
%import keyboard
%zeropage basicsafe

; The scanner by hand, on a real machine or in an emulator with its window: the matrix as
; it is, the modifiers, and every event as it comes (what it types, which key, the
; modifiers, its place).  STOP with no other key ends it.  Not part of a suite: an
; emulator cannot be told to hold keys of the matrix.
;
;       p8c -target c64 tests/keyboard/show.p8
;       x64sc -keymap 1 show.prg        (the positional keymap has the two shifts apart)

main {
    sub start() {
        txt.clear_screen()
        txt.print("keyboard scanner: stop ends\n\nmatrix:\n\n\nmods:\n\ntyped key mods place\n")
        keyboard.on()
        keyboard.repeat_keys = keyboard.REPEAT_ALL
        ubyte row = 10
        repeat {
            ^^ubyte all = keyboard.matrix()
            ubyte i
            txt.plot(0, 3)
            for i in 0 to kdev.ROWS - 1 {
                txt.print_ubhex(all[i], false)
                txt.spc()
            }
            if keyboard.ghosted
                txt.print("ghost")
            else
                txt.print("     ")
            txt.plot(6, 5)
            txt.print_ubbin(keyboard.mods(), false)
            ubyte typed, key, with = keyboard.get()
            if key != 0 {
                txt.plot(0, row)
                txt.print_ubhex(typed, true)
                txt.print("   ")
                txt.print_ubhex(key, true)
                txt.spc()
                txt.print_ubhex(with, true)
                txt.print("  ")
                txt.print_ub(keyboard.position)
                txt.print("   ")
                row++
                if row == 24
                    row = 10
                if key == 3 and with == 0
                    break
            }
        }
        keyboard.off()
        txt.plot(0, 24)
    }
}
