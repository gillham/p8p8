; Pads of the host library (host_input).  tests/hostsdk.sh runs it without a display: every
; routine is called, and what it draws does not depend on the controllers that happen to
; be plugged in.  With an argument it shows the pads and their names until the escape
; key, to try a controller by hand.
%import textio
%import host_input

main {
    sub report() {
        host_input.update()
        if host_input.pads[0] & host_input.START != 0
            txt.print("START ")
        else
            txt.print("- ")
    }

    sub start() {
        ubyte place
        uword all = 0
        txt.title("pads")
        txt.cls()
        host_input.init()
        repeat 4 {
            host_input.update()
            sys.waitvsync()
        }
        for place in 0 to host_input.PADS - 1 {
            ; (a place without a controller has no name, no buttons and its sticks in the middle)
            if not host_input.connected(place) {
                all |= host_input.pads[place] | host_input.pressed[place]
                if host_input.name(place)[0] != 0 or host_input.axis(place, host_input.AXIS_LEFT_X) != 0
                    all |= $8000
            }
        }
        txt.print("host_input: ")
        txt.print_ub(host_input.PADS)
        txt.print(" places, ")
        if host_input.count() <= host_input.PADS and all == 0 and not host_input.key(host_input.KEY_SPACE)
            txt.print("the empty ones hold nothing")
        else
            txt.print("something is wrong")
        ; Enter is START, but not with Command or Alt (the key for the whole screen), and not
        ; until it has been let go.  (The keys are set in SDL's own table: no one types here.)
        txt.nl()
        txt.print("enter: ")
        if host_input.keys_pad == 0 and host_input.keyboard != 0 and host_input.pads[0] & host_input.START == 0 {
            host_input.keyboard[host_input.KEY_ENTER] = 1
            report()
            host_input.keyboard[host_input.KEY_ENTER] = 0
            report()
            host_input.keyboard[host_input.KEY_LGUI] = 1
            host_input.keyboard[host_input.KEY_ENTER] = 1
            report()
            host_input.keyboard[host_input.KEY_LGUI] = 0
            report()
            host_input.keyboard[host_input.KEY_ENTER] = 0
            report()
            host_input.keyboard[host_input.KEY_ENTER] = 1
            report()
            host_input.keyboard[host_input.KEY_ENTER] = 0
            host_input.update()
        }
        else
            txt.print("not looked at")
        if not txt.save_bmp("pads.bmp")
            sys.exit(2)
        if sys.argc() > 1 {
            txt.plot(0, 2)
            txt.print("the pads, until the escape key:")
            repeat {
                host_input.update()
                for place in 0 to host_input.PADS - 1 {
                    txt.plot(0, 4 + place)
                    txt.print_ub(place)
                    txt.spc()
                    txt.print_uwbin(host_input.pads[place], false)
                    txt.spc()
                    txt.print_w(host_input.axis(place, host_input.AXIS_LEFT_X))
                    txt.print("      ")
                    txt.plot(30, 4 + place)
                    txt.print(host_input.name(place))
                    txt.print("                    ")
                }
                if host_input.key(host_input.KEY_ESCAPE)
                    break
                sys.waitvsync()
            }
        }
    }
}
