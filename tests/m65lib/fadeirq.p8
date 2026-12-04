; A fade run by the frame interrupt while the program does arithmetic of its own.
%import textio
%import mega65_palette
%zeropage basicsafe
main {
    ubyte[] colours = [255, 128, 0,   0, 64, 255]
    sub tick() {
        void mega65_palette.fade_step()
    }
    sub start() {
        mega65_palette.fade_in(32, 2, &colours, 20)
        mega65.on_vblank(&tick)
        uword n = 0
        uword sum = 0
        while mega65_palette.fading() {
            n++
            sum += n * 3 / 7        ; arithmetic in the main program meanwhile
        }
        uword took = mega65.frames
        sys.restore_irq()
        uword check = 0
        uword k
        for k in 1 to n
            check += k * 3 / 7
        txt.print_bool(sum == check)
        txt.spc()
        txt.print_bool(took >= 20 and took <= 22)
        txt.spc()
        txt.print_ubhex(@($d100 + 32), true)
        txt.print_ubhex(@($d201 + 32), true)
        txt.nl()
    }
}
