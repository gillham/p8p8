; Slate's runtime library in ROM, group 3b: MADE BY tools/slatertgen.py, with what it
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
        cx16.r0 = 10
        c, a = rt.entry(rt.U32_DEC0, 123)
        txt.print("U32_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 61035
        cx16.r0 = 10
        c, a = rt.entry(rt.U32_DEC0, 10240)
        txt.print("U32_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 1
        cx16.r0 = 3
        c, a = rt.entry(rt.U32_DEC0, 57920)
        txt.print("U32_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 1
        c, a = rt.entry(rt.U32_DEC0, 0)
        txt.print("U32_DEC0")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 4
        c, a = rt.entry(rt.U16_HEX, 2748)
        txt.print("U16_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 2
        c, a = rt.entry(rt.U16_HEX, 15)
        txt.print("U16_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 2
        c, a = rt.entry(rt.U16_HEX, 4660)
        txt.print("U16_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32772
        c, a = rt.entry(rt.U16_HEX, 48879)
        txt.print("U16_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 32769
        c, a = rt.entry(rt.U16_HEX, 10)
        txt.print("U16_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 57005
        cx16.r0 = 8
        c, a = rt.entry(rt.U32_HEX, 48879)
        txt.print("U32_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 57005
        cx16.r0 = 32776
        c, a = rt.entry(rt.U32_HEX, 48879)
        txt.print("U32_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 6
        c, a = rt.entry(rt.U32_HEX, 31)
        txt.print("U32_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 4660
        cx16.r0 = 3
        c, a = rt.entry(rt.U32_HEX, 22136)
        txt.print("U32_HEX")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 8
        c, a = rt.entry(rt.U16_BIN, 5)
        txt.print("U16_BIN")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 16
        c, a = rt.entry(rt.U16_BIN, 65535)
        txt.print("U16_BIN")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 16
        c, a = rt.entry(rt.U16_BIN, 32769)
        txt.print("U16_BIN")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 2
        c, a = rt.entry(rt.U16_BIN, 6)
        txt.print("U16_BIN")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 2
        c, a = rt.entry(rt.U32_BASE, 255)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65535
        cx16.r0 = 36
        c, a = rt.entry(rt.U32_BASE, 65535)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 65535
        cx16.r0 = 32804
        c, a = rt.entry(rt.U32_BASE, 65535)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 7
        c, a = rt.entry(rt.U32_BASE, 0)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 32804
        c, a = rt.entry(rt.U32_BASE, 1295)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 10
        c, a = rt.entry(rt.U32_BASE, 100)
        txt.print("U32_BASE")
        show_text(&b0)
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 1
        c, a = rt.entry(rt.U32_BASE, 5)
        txt.print("U32_BASE")
        show_u(" a=", a)
        show_carry()
        txt.nl()
        cx16.r10 = &b0
        cx16.r11 = 0
        cx16.r0 = 37
        c, a = rt.entry(rt.U32_BASE, 5)
        txt.print("U32_BASE")
        show_u(" a=", a)
        show_carry()
        txt.nl()
    }
}
