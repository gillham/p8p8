; A window: it is created, its first redraw event is answered by drawing a bar and a
; line of text in every rectangle the system names, and it is deleted again.  What is
; printed tells that each step happened.  (A real program with windows says "gui = 1"
; in its block slateapp and goes on waiting for events until EVENT_CLOSE.)
%import slate
%import textio

main {
    ubyte[slate.EVENT_SIZE] event
    str title = "Prog8"
    str greeting = "Hello from Prog8!"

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
        ubyte rects = 0
        for tries in 0 to 50 {
            if slate.poll(&event, 0, 10) == slate.EVENT_REDRAW {
                slate.redraw_begin(window)
                while slate.next_rect() {
                    rects++
                    slate.fill(0, 0, 240, 8, 2)
                    slate.text(12, 20, greeting, 3, 0)
                }
                break
            }
        }
        txt.print("redrawn: ")
        txt.print_bool(rects != 0)
        txt.nl()
        txt.print("screen: ")
        txt.print_uw(slate.screen_size())
        txt.spc()
        txt.print_bool(cx16.r8 > 400)
        txt.nl()
        slate.window_delete(window)
        txt.print("deleted\n")
    }
}
