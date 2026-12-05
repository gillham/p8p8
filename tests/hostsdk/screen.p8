; The host library's text screen (the library's targets/host): colours, the frame characters of
; CP437, cells set and read back, a line typed, a scroll, the ISO page.  tests/hostsdk.sh
; runs it without a display and compares the picture it saves.
%import textio
main {
    sub start() {
        ubyte k
        txt.title("p8p8 text screen")
        txt.color2(txt.COLOR_YELLOW, txt.COLOR_BLUE)
        txt.cls()
        ; a frame of double lines
        txt.setchr(0, 0, 201)
        txt.setchr(79, 0, 187)
        txt.setchr(0, 24, 200)
        txt.setchr(79, 24, 188)
        for k in 1 to 78 {
            txt.setchr(k, 0, 205)
            txt.setchr(k, 24, 205)
        }
        for k in 1 to 23 {
            txt.setchr(0, k, 186)
            txt.setchr(79, k, 186)
        }
        txt.plot(3, 2)
        txt.print("Hello from a window: ")
        txt.print_uw(12345)
        txt.plot(3, 4)
        txt.color(txt.COLOR_WHITE)
        txt.print("The quick brown fox jumps over the lazy dog. 0123456789")
        txt.plot(3, 5)
        txt.print("THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG  !\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~")
        txt.plot(3, 7)
        for k in 0 to 15 {
            txt.color2(k, txt.COLOR_BLACK)
            txt.chrout(219)
            txt.chrout(219)
        }
        txt.plot(3, 9)
        txt.color2(txt.COLOR_LIGHT_GREY, txt.COLOR_BLUE)
        for k in 1 to 31
            txt.setcc(3 + k * 2, 9, k, txt.COLOR_LIGHT_CYAN)
        txt.plot(3, 11)
        txt.rvs_on()
        txt.print(" reversed ")
        txt.rvs_off()
        txt.print(" shades ")
        txt.chrout(176)
        txt.chrout(177)
        txt.chrout(178)
        txt.chrout(219)
        txt.print("  suits ")
        txt.color2(txt.COLOR_LIGHT_RED, txt.COLOR_BLUE)
        txt.setchr(42, 11, 3)
        txt.setclr(42, 11, txt.COLOR_LIGHT_RED)
        txt.setchr(44, 11, 4)
        txt.setclr(44, 11, txt.COLOR_LIGHT_RED)
        txt.setchr(46, 11, 5)
        txt.setchr(48, 11, 6)
        ; a single line box
        txt.setcc(10, 14, 218, 15)
        txt.setcc(30, 14, 191, 15)
        txt.setcc(10, 18, 192, 15)
        txt.setcc(30, 18, 217, 15)
        for k in 11 to 29 {
            txt.setcc(k, 14, 196, 15)
            txt.setcc(k, 18, 196, 15)
        }
        for k in 15 to 17 {
            txt.setcc(10, k, 179, 15)
            txt.setcc(30, k, 179, 15)
        }
        txt.setcc(20, 14, 194, 15)
        txt.setcc(20, 18, 193, 15)
        txt.setcc(20, 16, 197, 15)
        txt.setcc(20, 15, 179, 15)
        txt.setcc(20, 17, 179, 15)
        txt.setcc(10, 16, 195, 15)
        txt.setcc(30, 16, 180, 15)
        for k in 11 to 29 {
            if k != 20
                txt.setcc(k, 16, 196, 15)
        }
        txt.typeahead("Ada\x0d")
        txt.plot(3, 20)
        txt.color2(txt.COLOR_WHITE, txt.COLOR_BLUE)
        txt.print("name? ")
        ^^ubyte answer = txt.readln()
        txt.plot(3, 21)
        txt.print("hello ")
        txt.print(answer)
        txt.print(", getchr(3,2) is ")
        txt.print_ub(txt.getchr(3, 2))
        ; the lines scroll: the frame's top goes, the answer stays
        txt.plot(0, 24)
        txt.nl()
        txt.iso()
        txt.plot(40, 20)
        txt.print(iso:"été, Größe, señor")
        if not txt.save_bmp("screen.bmp")
            sys.exit(2)
        ; (with an argument the window stays until a key is pressed)
        if sys.argc() > 1
            void txt.waitkey()
    }
}
