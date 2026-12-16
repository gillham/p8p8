; The Picocomputer 6502's video (make rp6502cmp): a bitmap of 4 bits a pixel on the top
; scanlines and the terminal on the ones below.  The picture after 60 frames is
; compared by its check sum (split.crc); it was looked at when that was written.

%import textio
%import rp6502_vga
%zeropage basicsafe
main {
    sub start() {
        bool ok = rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)
        ; a 4-bit bitmap of 320 by 160: bands of the sixteen colours
        ubyte band
        for band in 0 to 15
            rp6502_xram.fill(band * $0640, band * 17, 1600)     ; 10 rows of 160 bytes
        rp6502_vga.bitmap_config($ff00, 320, 160, $0000, rp6502_vga.BUILTIN)
        ok = ok and rp6502_vga.bitmap(rp6502_vga.BPP4, $ff00, 0, 0, 160)
        ok = ok and rp6502_vga.terminal(0, 160, 240)
        txt.print("\x0cbitmap above, terminal below\n")
        txt.print_bool(ok)
        txt.nl()
        repeat {
            sys.waitvsync()
        }
    }
}
