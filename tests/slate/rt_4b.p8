; Slate's runtime library in ROM, group 4b: MADE BY tools/slatertgen.py, with what it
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

        put(&b0, "12345")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "g")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "$")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "FFFF")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "0")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U16, &b0)
        txt.print("HEX_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "DEADbeef")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U32, &b0)
        txt.print("HEX_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "$123456789")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U32, &b0)
        txt.print("HEX_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "$0")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U32, &b0)
        txt.print("HEX_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "xyz")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.HEX_U32, &b0)
        txt.print("HEX_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "%101x")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.BIN_U16, &b0)
        txt.print("BIN_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "1111111111111111")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.BIN_U16, &b0)
        txt.print("BIN_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "11111111111111111")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.BIN_U16, &b0)
        txt.print("BIN_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "2")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.BIN_U16, &b0)
        txt.print("BIN_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "%")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.BIN_U16, &b0)
        txt.print("BIN_U16")
        show_u(" a=", a)
        show_u(" y=", cx16.r11)
        show_carry()
        txt.nl()
        put(&b0, "zz")
        cx16.r10 = 36
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "ZZ9")
        cx16.r10 = 36
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "777")
        cx16.r10 = 8
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "789")
        cx16.r10 = 8
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "1z141z3")
        cx16.r10 = 36
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "1z141z4")
        cx16.r10 = 36
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "11")
        cx16.r10 = 1
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "11")
        cx16.r10 = 37
        cx16.r11 = 0
        c, a = rt.entry(rt.BASE_U32, &b0)
        txt.print("BASE_U32")
        show_u(" r0=", cx16.r0)
        show_carry()
        txt.nl()
        put(&b0, "$1F")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
        put(&b0, "0x1f")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
        put(&b0, "%101")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
        put(&b0, "123")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
        put(&b0, "0")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
        put(&b0, "")
        cx16.r10 = 0
        cx16.r11 = 0
        c, a = rt.entry(rt.ANY_U32, &b0)
        txt.print("ANY_U32")
        show_long(" ay=", cx16.r11, a)
        show_u(" r0=", cx16.r0)
        txt.nl()
    }
}
