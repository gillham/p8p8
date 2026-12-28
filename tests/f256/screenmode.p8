; The screen mode: 80 by 60 at the start whatever the last program left (the start clears
; VICKY's two doubling bits), and txt.width() and txt.height() after set_screen_mode().
%import textio

main {
    sub bits() -> ubyte {
        ubyte io = f256.io_ctrl
        f256.io_ctrl = io & %11111000
        ubyte b = f256.VKY_MSTR_CTRL_1 & %00000110
        f256.io_ctrl = io
        return b
    }

    sub show() {
        txt.print("bits ")
        txt.print_ub(bits())
        txt.print(" size ")
        txt.print_ub(txt.width())
        txt.chrout('x')
        txt.print_ub(txt.height())
        txt.nl()
    }

    sub start() {
        ubyte mode
        show()
        for mode in 1 to 3 {
            f256.set_screen_mode(mode)
            show()
        }
        f256.set_screen_mode(0)
        show()
    }
}
