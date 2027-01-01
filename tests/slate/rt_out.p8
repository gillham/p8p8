; Slate's runtime library in ROM, the output block (group 9): text collected in a buffer
; of the program's and written to its output, at the end of each line or when the buffer
; is full; a block without a handle, whose text stays in the buffer; templates.
%import textio
%import slate_rt

slateapp {
    %option force_output
    %asm {{
system = 6
    }}
}

main {
    ubyte[16] small
    ubyte[80] buffer
    ubyte[rt.OUT_LENGTH] block
    ubyte[rt.OUT_LENGTH] keeper
    uword[] @nosplit arguments = [42, $ffd6, &greet, 'x', $beef, 7, 5, &greet, 7, &greet]
    uword[] @nosplit longs = [$86a0, $0001, $0000, $8000]
    str greet = "hello"
    bool c
    uword a

    sub out(uword entry, uword value) {
        cx16.r10 = &block
        c, a = rt.entry(entry, value)
    }

    sub start() {
        if not rt.ready() {
            txt.print("the runtime library is not the one this was built for\n")
            return
        }
        ; a block for handle 1 with a buffer of 16 bytes, written at every line feed
        cx16.r10 = &block
        cx16.r11 = &small
        cx16.r0 = 16
        cx16.r1 = rt.OUT_LINES
        c, a = rt.entry(rt.OUT_INIT, 1)
        out(rt.OUT_STRING, "short\n")
        out(rt.OUT_STRING, "a line that is longer than the buffer of sixteen\n")
        ubyte i
        for i in 0 to 39
            out(rt.OUT_CHAR, 'a' + i % 26)
        out(rt.OUT_CHAR, '\n')
        cx16.r11 = 5
        out(rt.OUT_BYTES, "bytes and more")
        out(rt.OUT_STRING, " no line end yet")
        out(rt.OUT_FLUSH, 0)
        out(rt.OUT_FLUSH, 0)
        c, a = rt.entry(rt.PRINT, "\nprinted at once\n")

        ; templates, to the same block
        cx16.r11 = &arguments
        out(rt.OUT_FORMAT, "%d %d [%s] %c %x %05u|%-5u|%.3s|%*s|\n")
        cx16.r11 = &longs
        out(rt.OUT_FORMAT, "%lu %ld 100%%\n")

        ; a block without a handle: the text stays in its buffer
        buffer[0] = 0
        cx16.r10 = &keeper
        cx16.r11 = &buffer
        cx16.r0 = 20
        cx16.r1 = 0
        c, a = rt.entry(rt.OUT_INIT, rt.OUT_NONE)
        cx16.r10 = &keeper
        c, a = rt.entry(rt.OUT_STRING, "kept ")
        cx16.r10 = &keeper
        cx16.r11 = &arguments
        c, a = rt.entry(rt.OUT_FORMAT, "%d+%d")
        txt.print(&buffer)
        txt.spc()
        txt.print_bool(c)
        txt.nl()
        cx16.r10 = &keeper
        c, a = rt.entry(rt.OUT_STRING, " and this does not fit any more")
        txt.print(&buffer)
        txt.spc()
        txt.print_bool(c)
        txt.spc()
        txt.print_uw(a)
        txt.nl()
    }
}
