%import textio
%import rp6502_input
%zeropage basicsafe

; The Picocomputer 6502's keyboard, gamepads, mouse and tablet (make rp6502cmp, driven
; by the emulator's script devices.script, which presses and moves things and waits for
; what this program prints of them).  Each line is printed when its state changes.
main {
    sub start() {
        void rp6502_input.keyboard_on($ff00)
        void rp6502_input.gamepads_on($ff20)
        void rp6502_input.mouse_on($ff48)
        void rp6502_input.tablet_on($ff50)
        txt.print("ready\n")
        ubyte keys = 255
        ubyte pad = 255
        uword pad_sum = $ffff
        uword spot = $ffff
        repeat {
            sys.waitvsync()
            ubyte now = 0
            if rp6502_input.key(rp6502_input.KEY_SPACE)
                now |= 1
            if rp6502_input.key(rp6502_input.KEY_ARROW_LEFT)
                now |= 2
            if rp6502_input.key(rp6502_input.KEY_SHIFT_LEFT)
                now |= 4
            if rp6502_input.any_key()
                now |= 8
            if rp6502_input.caps_lock()
                now |= 16
            if now != keys {
                keys = now
                txt.print("keys ")
                txt.print_ub(keys)
                txt.nl()
            }
            if rp6502_input.key(rp6502_input.KEY_ESCAPE)
                break

            bool there = rp6502_input.gamepad(1)
            uword sum = mkword(rp6502_input.pad_dpad, rp6502_input.pad_btn0) + rp6502_input.pad_btn1 + rp6502_input.pad_l2
                + (rp6502_input.pad_lx as ubyte) + (rp6502_input.pad_ry as ubyte) * $0003
            if sum != pad_sum {
                pad_sum = sum
                txt.print("pad ")
                txt.print_bool(there)
                txt.spc()
                txt.print_ubhex(rp6502_input.pad_dpad, false)
                txt.spc()
                txt.print_ubhex(rp6502_input.pad_btn0, false)
                txt.spc()
                txt.print_ubhex(rp6502_input.pad_btn1, false)
                txt.spc()
                txt.print_b(rp6502_input.pad_lx)
                txt.spc()
                txt.print_b(rp6502_input.pad_ry)
                txt.spc()
                txt.print_ub(rp6502_input.pad_l2)
                txt.nl()
            }

            rp6502_input.mouse()
            if rp6502_input.mouse_dx != 0 or rp6502_input.mouse_dy != 0 or rp6502_input.mouse_dwheel != 0 {
                txt.print("mouse ")
                txt.print_b(rp6502_input.mouse_dx)
                txt.spc()
                txt.print_b(rp6502_input.mouse_dy)
                txt.spc()
                txt.print_b(rp6502_input.mouse_dwheel)
                txt.spc()
                txt.print_ub(rp6502_input.mouse_buttons)
                txt.nl()
            }

            rp6502_input.tablet()
            uword where = rp6502_input.tablet_x * 3 + rp6502_input.tablet_y + rp6502_input.tablet_flags
            if where != spot {
                spot = where
                txt.print("tablet ")
                txt.print_uw(rp6502_input.tablet_x)
                txt.spc()
                txt.print_uw(rp6502_input.tablet_y)
                txt.spc()
                txt.print_ubhex(rp6502_input.tablet_flags, false)
                txt.nl()
            }
        }
        txt.print("done\n")
    }
}
