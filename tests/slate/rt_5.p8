; Slate's runtime library in ROM, group 5: MADE BY tools/slatertgen.py, with what it
; must print in the .out file beside it.  Do not change it by hand.
%import textio
%import slate_rt

slateapp {
    %option force_output
    %asm {{
system = 6
    }}
}

main {
    ubyte[96] b0
    ubyte[96] b1
    ubyte[96] b2
    ubyte[96] b3
    bool c
    uword a

    sub put(uword buffer, str text) {
        ubyte i = 0
        repeat {
            @(buffer + i) = text[i]
            if text[i] == 0
                break
            i++
        }
    }
    sub show_text(uword buffer) {
        txt.print(" [")
        txt.print(buffer)
        txt.chrout(']')
    }
    sub show_u(str label, uword v) {
        txt.print(label)
        txt.print_uw(v)
    }
    sub show_s(str label, word v) {
        txt.print(label)
        txt.print_w(v)
    }
    sub show_long(str label, uword high, uword low) {
        txt.print(label)
        txt.print_uwhex(high, false)
        txt.print_uwhex(low, false)
    }
    sub show_carry() {
        txt.print(" c=")
        txt.chrout('0' + (c as ubyte))
    }

    sub start() {
        if not rt.ready() {
            txt.print("the runtime library is not the one this was built for\n")
            return
        }

        put(&b0, "1234567")
        cx16.r10 = &b0+2
        cx16.r11 = 5
        c, a = rt.entry(rt.MEM_COPY, &b0)
        txt.print("MEM_COPY")
        show_text(&b0)
        txt.nl()
        put(&b0, "1234567")
        cx16.r10 = &b0
        cx16.r11 = 5
        c, a = rt.entry(rt.MEM_COPY, &b0+2)
        txt.print("MEM_COPY")
        show_text(&b0)
        txt.nl()
        put(&b0, "abcdef")
        put(&b1, "......")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.MEM_COPY, &b0)
        txt.print("MEM_COPY")
        show_text(&b1)
        txt.nl()
        put(&b0, "abcdef")
        put(&b1, "......")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.MEM_COPY, &b0)
        txt.print("MEM_COPY")
        show_text(&b1)
        txt.nl()
        put(&b0, "abcdef")
        cx16.r10 = &b0
        cx16.r11 = 4
        c, a = rt.entry(rt.MEM_FILL, 42)
        txt.print("MEM_FILL")
        show_text(&b0)
        txt.nl()
        put(&b0, "abcdef")
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.MEM_FILL, 4650)
        txt.print("MEM_FILL")
        show_text(&b0)
        txt.nl()
        put(&b0, "abcdefg")
        cx16.r10 = &b0
        cx16.r11 = 3
        c, a = rt.entry(rt.MEM_FILL_WORD, 31096)
        txt.print("MEM_FILL_WORD")
        show_text(&b0)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abd")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.MEM_COMPARE, &b0)
        txt.print("MEM_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abd")
        cx16.r10 = &b1
        cx16.r11 = 2
        c, a = rt.entry(rt.MEM_COMPARE, &b0)
        txt.print("MEM_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abd")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 3
        c, a = rt.entry(rt.MEM_COMPARE, &b0)
        txt.print("MEM_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "abc")
        put(&b1, "abc")
        cx16.r10 = &b1
        cx16.r11 = 0
        c, a = rt.entry(rt.MEM_COMPARE, &b0)
        txt.print("MEM_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "\x80")
        put(&b1, "\x7f")
        cx16.r10 = &b1
        cx16.r11 = 1
        c, a = rt.entry(rt.MEM_COMPARE, &b0)
        txt.print("MEM_COMPARE")
        show_u(" a=", a)
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 5
        cx16.r11 = 108
        c, a = rt.entry(rt.MEM_FIND, &b0)
        txt.print("MEM_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 5
        cx16.r11 = 122
        c, a = rt.entry(rt.MEM_FIND, &b0)
        txt.print("MEM_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "hello")
        cx16.r10 = 5
        cx16.r11 = 104
        c, a = rt.entry(rt.MEM_FIND, &b0)
        txt.print("MEM_FIND")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "abcdef")
        put(&b1, "UVWXYZ")
        cx16.r10 = &b1
        cx16.r11 = 4
        c, a = rt.entry(rt.MEM_SWAP, &b0)
        txt.print("MEM_SWAP")
        show_text(&b0)
        show_text(&b1)
        txt.nl()
        put(&b0, "abcdef")
        cx16.r10 = 0
        cx16.r11 = 5
        c, a = rt.entry(rt.MEM_REVERSE, &b0)
        txt.print("MEM_REVERSE")
        show_text(&b0)
        txt.nl()
        put(&b0, "abcdef")
        cx16.r10 = 0
        cx16.r11 = 1
        c, a = rt.entry(rt.MEM_REVERSE, &b0)
        txt.print("MEM_REVERSE")
        show_text(&b0)
        txt.nl()
    }
}
