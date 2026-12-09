%import textio
%import keyboard
%zeropage basicsafe

; The keyboard scanner's shared part, on a keyboard that the test holds the keys of
; (make keycheck): what events come of which scans.  The same on the host and on a C64.

main {
    sub start() {
        keyboard.start()

        txt.print("one: ")
        press(10)
        scan(1)
        events()

        txt.print("held: ")
        scan(40)
        events()

        txt.print("lshift: ")
        release_all()
        scan(1)
        press(15)
        scan(1)
        press(10)
        scan(1)
        events()

        txt.print("early: ")
        release_all()
        scan(1)
        press(52)                       ; right shift
        press(20)
        scan(1)
        release(52)
        scan(1)
        events()                        ; still with right shift

        txt.print("3 keys: ")
        release_all()
        scan(1)
        press(9)
        press(18)
        scan(1)
        press(27)
        scan(1)
        events()

        txt.print("corner: ")
        release_all()
        scan(1)
        press(9)                        ; row 1 bit 1
        press(12)                       ; row 1 bit 4
        press(17)                       ; row 2 bit 1
        scan(1)
        events()
        press(20)                       ; row 2 bit 4: the fourth corner, real or not
        scan(1)
        txt.print_bool(keyboard.ghosted)
        txt.spc()
        events()

        txt.print("stick: ")
        release_all()
        scan(1)
        kdev.trusted = false
        press(30)
        scan(1)
        events()
        kdev.trusted = true
        scan(1)
        events()

        txt.print("space: ")
        release_all()
        scan(1)
        press(60)
        scan(1 + 24 + 3 + 3)            ; the press, the delay, two more
        events()

        txt.print("last: ")
        release_all()
        scan(1)
        keyboard.repeat_keys = keyboard.REPEAT_ALL
        press(33)
        scan(1)
        press(34)
        scan(24)
        release(34)                     ; the last one let go: the first does not start
        scan(40)
        events()
        keyboard.repeat_keys = keyboard.REPEAT_SOME

        txt.print("state: ")
        release_all()
        scan(1)
        press(61)                       ; C=
        press(58)                       ; CTRL
        press(44)
        scan(1)
        txt.print_ub(keyboard.mods())
        txt.spc()
        txt.print_bool(keyboard.down(44))
        txt.spc()
        txt.print_bool(keyboard.down(45))
        txt.spc()
        ^^ubyte all = keyboard.matrix()
        txt.print_ub(all[5])
        txt.spc()
        events()

        txt.print("full: ")
        release_all()
        scan(1)
        ubyte k
        for k in 0 to 19 {
            press(24 + k % 8)
            scan(1)
            release_all()
            scan(1)
        }
        ubyte count = 0
        while keyboard.waiting() {
            void keyboard.get()
            count++
        }
        txt.print_ub(count)
        txt.nl()

        txt.print("flush: ")
        press(10)
        scan(1)
        keyboard.flush()
        events()
        txt.print("done\n")
    }

    ubyte[] bits = [1, 2, 4, 8, 16, 32, 64, 128]

    sub press(ubyte code) {
        kdev.fake[code >> 3] |= bits[code & 7]
    }

    sub release(ubyte code) {
        kdev.fake[code >> 3] &= ~bits[code & 7]
    }

    sub release_all() {
        ubyte i
        for i in 0 to kdev.ROWS - 1
            kdev.fake[i] = 0
    }

    sub scan(ubyte times) {
        repeat times
            keyboard.step()
    }

    ; every waiting event as typed/key/modifiers
    sub events() {
        ubyte typed
        ubyte key
        ubyte with
        bool any = false
        repeat {
            typed, key, with = keyboard.get()
            if key == 0
                break
            if any
                txt.spc()
            any = true
            txt.print_ub(typed)
            txt.chrout('/')
            txt.print_ub(key)
            txt.chrout('/')
            txt.print_ub(with)
        }
        if not any
            txt.chrout('-')
        txt.nl()
    }
}
