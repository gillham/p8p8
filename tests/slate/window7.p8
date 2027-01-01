; A window the toolkit draws (system version 7): the program lists what the window
; shows, a bar and a line of text, and gives every event to tk_default, which redraws
; and moves the window as the event asks.  One entry is drawn again with tk_draw.
%import slate
%import textio

slateapp {
    %option force_output
    %asm {{
system = 7
    }}
}

main {
    ubyte[slate.EVENT_SIZE] event
    str title = "Prog8"
    str greeting = "Drawn by the toolkit"
    uword[] @nosplit shown = [
        slate.DRAW_BOX, 0, 0, 240, 8, 2,
        slate.DRAW_TEXT, 12, 20, 3, 0, &greeting,
        0]

    sub start() {
        bool failed
        uword window
        failed, window = slate.window_create(160, 120, 240, 48, title, slate.WIN_CLOSE)
        txt.print("created: ")
        txt.print_bool(not failed and window != 0)
        txt.nl()
        if failed
            return
        ubyte tries
        bool redrawn = false
        bool refused = true
        for tries in 0 to 50 {
            ubyte code = slate.poll(&event, 0, 10)
            ubyte result
            failed, result = slate.tk_default(code, &event, &shown)
            if code == slate.EVENT_REDRAW {
                redrawn = true
                refused = failed
                break
            }
        }
        txt.print("redraw event: ")
        txt.print_bool(redrawn)
        txt.print(" answered: ")
        txt.print_bool(not refused)
        txt.nl()
        ubyte again
        failed, again = slate.tk_draw(window, &shown + 12)
        txt.print("drawn again: ")
        txt.print_bool(not failed)
        txt.nl()
        slate.window_delete(window)
        txt.print("deleted\n")
    }
}
