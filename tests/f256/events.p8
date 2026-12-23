; Events: a handler set in f256.on_event sees every event after the library has filed it,
; the keys are in the key buffer all the same, and the joystick's state is in f256.joy0.
%import textio

main {
    ubyte presses = 0
    ubyte releases = 0
    ubyte sticks = 0

    sub handler() {
        when f256.event.type {
            f256.event.key.PRESSED -> presses++
            f256.event.key.RELEASED -> releases++
            f256.event.JOYSTICK -> sticks++
        }
    }

    sub start() {
        f256.on_event = &handler
        ; the joystick goes up and back, its button down and back, then two keys
        while sticks < 4
            void f256.poll()
        txt.print("joystick events: ")
        txt.print_ub(sticks)
        txt.print(" now ")
        txt.print_ub(f256.joy0 & $1f)
        txt.nl()
        while releases < 2
            void f256.poll()
        txt.print("keys: ")
        txt.print_ub(presses)
        txt.spc()
        txt.print_ub(releases)
        txt.print(" buffered: ")
        txt.chrout(f256.key_get())
        txt.chrout(f256.key_get())
        txt.print_ub(f256.key_get())
        txt.nl()
        f256.on_event = 0
    }
}
