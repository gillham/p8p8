; Slate's runtime library in ROM, group 9: MADE BY tools/slatertgen.py, with what it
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

        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 6
        cx16.r1 = 32
        c, a = rt.entry(rt.U16_FIELD, 42)
        txt.print("U16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 6
        cx16.r1 = 48
        c, a = rt.entry(rt.U16_FIELD, 42)
        txt.print("U16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 3
        cx16.r1 = 32
        c, a = rt.entry(rt.U16_FIELD, 65535)
        txt.print("U16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 1
        cx16.r1 = 32
        c, a = rt.entry(rt.U16_FIELD, 0)
        txt.print("U16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 2
        cx16.r1 = 42
        c, a = rt.entry(rt.U16_FIELD, 7)
        txt.print("U16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 6
        cx16.r1 = 32
        c, a = rt.entry(rt.S16_FIELD, 65494)
        txt.print("S16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 6
        cx16.r1 = 48
        c, a = rt.entry(rt.S16_FIELD, 65494)
        txt.print("S16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 3
        cx16.r1 = 48
        c, a = rt.entry(rt.S16_FIELD, 32768)
        txt.print("S16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 4
        cx16.r1 = 48
        c, a = rt.entry(rt.S16_FIELD, 5)
        txt.print("S16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 2
        cx16.r1 = 48
        c, a = rt.entry(rt.S16_FIELD, 65535)
        txt.print("S16_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 1
        cx16.r0 = 10
        cx16.r1 = 32
        c, a = rt.entry(rt.U32_FIELD, 34464)
        txt.print("U32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65535
        cx16.r0 = 4
        cx16.r1 = 48
        c, a = rt.entry(rt.U32_FIELD, 65535)
        txt.print("U32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 3
        cx16.r1 = 48
        c, a = rt.entry(rt.U32_FIELD, 0)
        txt.print("U32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65534
        cx16.r0 = 10
        cx16.r1 = 48
        c, a = rt.entry(rt.S32_FIELD, 31072)
        txt.print("S32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32768
        cx16.r0 = 12
        cx16.r1 = 32
        c, a = rt.entry(rt.S32_FIELD, 0)
        txt.print("S32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32767
        cx16.r0 = 11
        cx16.r1 = 48
        c, a = rt.entry(rt.S32_FIELD, 65535)
        txt.print("S32_FIELD")
        show_text(&b0)
        show_u(" a=", a)
        txt.nl()
    }
}
