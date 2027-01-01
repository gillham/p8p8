; Slate's runtime library in ROM, group 4a: MADE BY tools/slatertgen.py, with what it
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

        put(&b0, "12345xyz")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "99999")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "x1")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "65535")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "65536")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "007")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U16, &b0)
        txt.print("DEC_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "-32768")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "+17")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "-")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "32767")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "32768")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "-32769")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "-0")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "12-3")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S16, &b0)
        txt.print("DEC_S16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "4294967295")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U32, &b0)
        txt.print("DEC_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "4294967296")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U32, &b0)
        txt.print("DEC_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "100000")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U32, &b0)
        txt.print("DEC_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U32, &b0)
        txt.print("DEC_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "12ab")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_U32, &b0)
        txt.print("DEC_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "-2147483648")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "2147483647")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "2147483648")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "-5")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "+")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "-2147483649")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.DEC_S32, &b0)
        txt.print("DEC_S32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "1aBc")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "$ff")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
    }
}
