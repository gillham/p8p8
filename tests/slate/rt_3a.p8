; Slate's runtime library in ROM, group 3a: MADE BY tools/slatertgen.py, with what it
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
        c, a = rt.entry(rt.U16_DEC, 0)
        txt.print("U16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U16_DEC, 7)
        txt.print("U16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U16_DEC, 1000)
        txt.print("U16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U16_DEC, 65535)
        txt.print("U16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U16_DEC, 32768)
        txt.print("U16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S16_DEC, 0)
        txt.print("S16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S16_DEC, 65535)
        txt.print("S16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S16_DEC, 32768)
        txt.print("S16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S16_DEC, 32767)
        txt.print("S16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S16_DEC, 100)
        txt.print("S16_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U32_DEC, 0)
        txt.print("U32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 1
        c, a = rt.entry(rt.U32_DEC, 34464)
        txt.print("U32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65535
        c, a = rt.entry(rt.U32_DEC, 65535)
        txt.print("U32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 1
        c, a = rt.entry(rt.U32_DEC, 0)
        txt.print("U32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.S32_DEC, 0)
        txt.print("S32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65535
        c, a = rt.entry(rt.S32_DEC, 65535)
        txt.print("S32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32768
        c, a = rt.entry(rt.S32_DEC, 0)
        txt.print("S32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32767
        c, a = rt.entry(rt.S32_DEC, 65535)
        txt.print("S32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65534
        c, a = rt.entry(rt.S32_DEC, 31072)
        txt.print("S32_DEC")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 3
        c, a = rt.entry(rt.U16_DEC0, 7)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 5
        c, a = rt.entry(rt.U16_DEC0, 42)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 2
        c, a = rt.entry(rt.U16_DEC0, 1234)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 5
        c, a = rt.entry(rt.U16_DEC0, 65535)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 1
        c, a = rt.entry(rt.U16_DEC0, 0)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "unchanged")
        cx16.r10 = &b0
        cx16.r11 = 0
        c, a = rt.entry(rt.U16_DEC0, 5)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        put(&b0, "unchanged")
        cx16.r10 = &b0
        cx16.r11 = 6
        c, a = rt.entry(rt.U16_DEC0, 5)
        txt.print("U16_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
    }
}
