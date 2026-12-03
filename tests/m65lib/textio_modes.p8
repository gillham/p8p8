; textio's cell routines, fills and scrolls in each of the KERNAL's screens: 80 by 25, 40 by 25, 80 by 50.
%import textio
%zeropage basicsafe

main {
    ubyte[80] log
    ubyte n

    sub put(ubyte v) {
        log[n] = v
        n++
    }

    sub check(ubyte mode) {
        ; in the current mode: sizes, cells at the corners, the scrolls
        ubyte w = txt.width()
        ubyte h = txt.height()
        put(w)
        put(h)
        txt.fill_screen(sc:'.', 5)
        put(txt.getchr(w-1, h-1))
        put(txt.getclr(w-1, h-1) & 15)
        txt.setchr(w-1, h-1, sc:'a')
        txt.setclr(w-1, h-1, 2)
        txt.setcc(3, 2, sc:'b', 7)
        txt.setcc(0, 0, sc:'c', 3)
        put(txt.getchr(w-1, h-1))
        put(txt.getclr(w-1, h-1) & 15)
        put(txt.getchr(3, 2))
        put(txt.getclr(3, 2) & 15)
        txt.scroll_left(true)
        put(txt.getchr(2, 2))
        put(txt.getclr(2, 2) & 15)
        put(txt.getchr(w-2, h-1))
        put(txt.getchr(w-1, 0))         ; the last column stays
        txt.scroll_right(true)
        txt.scroll_right(true)
        put(txt.getchr(4, 2))
        put(txt.getclr(4, 2) & 15)
        put(txt.getchr(0, 1))           ; the first column stays
        txt.scroll_up(true)
        put(txt.getchr(4, 1))
        put(txt.getclr(4, 1) & 15)
        txt.scroll_down(false)
        txt.scroll_down(false)
        put(txt.getchr(4, 3))
        put(txt.getclr(4, 3) & 15)      ; colours were not moved
        put(txt.getclr(4, 1) & 15)
        put(255)
    }

    sub start() {
        check(80)
        txt.chrout(27)
        txt.chrout('4')
        check(40)
        txt.chrout(27)
        txt.chrout('5')
        check(50)
        txt.chrout(27)
        txt.chrout('8')
        txt.color(1)
        txt.cls()
        ubyte i
        for i in 0 to n-1 {
            if log[i] == 255
                txt.nl()
            else {
                txt.print_ub(log[i])
                txt.spc()
            }
        }
    }
}
