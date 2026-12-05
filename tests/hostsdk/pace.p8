; The pace of host.wait_frame(): 60 frames a second by a clock that runs on, so a frame
; that sleeps too long is made up for.  tests/hostsdk.sh runs it; it prints to the
; terminal's stderr (host.log).
%import host
%import host_tiles

main {
    sub start() {
        host_tiles.init(40, 30)
        ; (the first frames, while the window settles, are not timed)
        repeat 10
            host.wait_frame()
        long before = host.ticks_ms()
        ubyte k
        for k in 0 to 119 {
            ; work of uneven length, as a game's turns are
            if k & 7 == 0
                host.SDL_Delay(9)
            host_tiles.put(1, k & 31, 5, 0, 0)
            host.wait_frame()
        }
        long took = host.ticks_ms() - before
        if took >= 1960 and took <= 2040
            host.log("120 frames: two seconds")
        else if took < 1960
            host.log("120 frames: less than two seconds")
        else
            host.log("120 frames: more than two seconds")
        if sys.argc() > 1 {
            ; (with an argument: the number itself)
            txt_number(took)
        }
    }

    sub txt_number(long value) {
        ubyte[12] text
        ubyte n = 11
        text[11] = 0
        repeat {
            n--
            text[n] = '0' + lsb(value % 10)
            value /= 10
            if value == 0
                break
        }
        host.log(&text + n)
    }
}
