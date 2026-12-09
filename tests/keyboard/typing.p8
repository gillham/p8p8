%import textio
%import keyboard
%zeropage basicsafe

; The scanner by hand, as a typewriter: what is typed appears as text, so that a missed or
; doubled letter shows.  Return starts a line, DEL takes a character back; keys that type
; nothing printable are not shown.  STOP ends it and says how many keys came, and how
; many were lost because the queue was full.  The screen is in small and capital letters
; while it runs.
;
;       p8c -target c64 tests/keyboard/typing.p8

main {
    sub start() {
        txt.lowercase()                     ; small and capital letters, as text is typed
        txt.clear_screen()
        txt.print("type; stop ends\n\n")
        keyboard.on()
        uword count = 0
        repeat {
            ubyte typed, key, with = keyboard.get()
            if key == 0
                continue
            if key == 3 and with == 0
                break
            count++
            if typed == $0d
                txt.nl()
            else if typed == $14 {
                txt.chrout($9d)             ; left, a space over it, left again
                txt.chrout(' ')
                txt.chrout($9d)
            }
            else if (typed >= $20 and typed < $80) or typed >= $a0
                txt.chrout(typed)
        }
        keyboard.off()
        txt.print("\n\nkeys: ")
        txt.print_uw(count)
        txt.print("  lost: ")
        txt.print_uw(keyboard.lost)
        txt.nl()
        txt.uppercase()                     ; (the machine's own letters again)
    }
}
