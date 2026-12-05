; Pads in the SDL window (sdl_input).  tests/sdltext.sh runs it without a display: every
; routine is called, and what it draws does not depend on the controllers that happen to
; be plugged in.  With an argument it shows the pads and their names until the escape
; key, to try a controller by hand.
%import textio
%import sdl_input

main {
    sub start() {
        ubyte place
        uword all = 0
        txt.title("pads")
        txt.cls()
        sdl_input.init()
        repeat 4 {
            sdl_input.update()
            sys.waitvsync()
        }
        for place in 0 to sdl_input.PADS - 1 {
            ; (a place without a controller has no name, no buttons and its sticks in the middle)
            if not sdl_input.connected(place) {
                all |= sdl_input.pads[place] | sdl_input.pressed[place]
                if sdl_input.name(place)[0] != 0 or sdl_input.axis(place, sdl_input.AXIS_LEFT_X) != 0
                    all |= $8000
            }
        }
        txt.print("sdl_input: ")
        txt.print_ub(sdl_input.PADS)
        txt.print(" places, ")
        if sdl_input.count() <= sdl_input.PADS and all == 0 and not sdl_input.key(sdl_input.KEY_SPACE)
            txt.print("the empty ones hold nothing")
        else
            txt.print("something is wrong")
        if not txt.save_bmp("pads.bmp")
            sys.exit(2)
        if sys.argc() > 1 {
            txt.plot(0, 2)
            txt.print("the pads, until the escape key:")
            repeat {
                sdl_input.update()
                for place in 0 to sdl_input.PADS - 1 {
                    txt.plot(0, 4 + place)
                    txt.print_ub(place)
                    txt.spc()
                    txt.print_uwbin(sdl_input.pads[place], false)
                    txt.spc()
                    txt.print_w(sdl_input.axis(place, sdl_input.AXIS_LEFT_X))
                    txt.print("      ")
                    txt.plot(30, 4 + place)
                    txt.print(sdl_input.name(place))
                    txt.print("                    ")
                }
                if sdl_input.key(sdl_input.KEY_ESCAPE)
                    break
                sys.waitvsync()
            }
        }
    }
}
